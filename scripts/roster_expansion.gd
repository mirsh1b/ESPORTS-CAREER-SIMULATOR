extends RefCounted

# Stable append-only identity range. Public participation has sources.
# Elo, roles, ages and goals are simulated, never claims of current real stats.
const FIRST_ID := 900030
const Special = preload("res://scripts/special_npc.gd")
const DATA = [
	{"name":"Shoke","role":"RIFLER","base":65,"seed_elo":2900,"age":27,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/streamers-league-1","source_elo":0,"reference_status":"ESTIMATE","ru":"Shoke участвовал в медийном турнире CS2 в составе Buster. В ESPORTS CAREER SIMULATOR его игровая цель — собрать медийную пятёрку и выиграть LAN. Рейтинг и дальнейшая карьера моделируются.","en":"Shoke participated in a CS2 media tournament with Buster. In ESPORTS CAREER SIMULATOR his simulated goal is to assemble a media five and win a LAN. Ratings and future career are simulated."},
	{"name":"Renatko","role":"AWP","base":64,"seed_elo":2800,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"Renatko участвовал в медийном турнире CS2 в составе By_Owl. В ESPORTS CAREER SIMULATOR его игровая цель — закрепить место основного снайпера в постоянном стаке. Рейтинг и дальнейшая карьера моделируются.","en":"Renatko participated in a CS2 media tournament with By_Owl. In ESPORTS CAREER SIMULATOR his simulated goal is to secure the main AWPer position in a regular stack. Ratings and future career are simulated."},
	{"name":"Baby Melo","role":"ENTRY","base":48,"seed_elo":1900,"age":19,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"Baby Melo участвовал в медийном турнире CS2 в составе Shadowkek. В ESPORTS CAREER SIMULATOR его игровая цель — сохранять концентрацию под вниманием зрителей. Рейтинг и дальнейшая карьера моделируются.","en":"Baby Melo participated in a CS2 media tournament with Shadowkek. In ESPORTS CAREER SIMULATOR his simulated goal is to stay focused under audience attention. Ratings and future career are simulated."},
	{"name":"CS2NEWS","role":"IGL","base":54,"seed_elo":2250,"age":27,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"CS2NEWS участвовал в медийном турнире CS2 в составе CS2NEWS. В ESPORTS CAREER SIMULATOR его игровая цель — создать узнаваемый состав для медийных турниров. Рейтинг и дальнейшая карьера моделируются.","en":"CS2NEWS participated in a CS2 media tournament with CS2NEWS. In ESPORTS CAREER SIMULATOR his simulated goal is to build a recognizable media tournament roster. Ratings and future career are simulated."},
	{"name":"swetsi","role":"RIFLER","base":59,"seed_elo":2500,"age":23,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"swetsi участвовал в медийном турнире CS2 в составе CS2NEWS. В ESPORTS CAREER SIMULATOR его игровая цель — поднять стабильность игры на нескольких картах. Рейтинг и дальнейшая карьера моделируются.","en":"swetsi participated in a CS2 media tournament with CS2NEWS. In ESPORTS CAREER SIMULATOR his simulated goal is to improve consistency across several maps. Ratings and future career are simulated."},
	{"name":"Solo","role":"IGL","base":53,"seed_elo":2100,"age":35,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"Solo участвовал в медийном турнире CS2 в составе Hooch. В ESPORTS CAREER SIMULATOR его игровая цель — перенести опыт командных решений в Counter-Strike. Рейтинг и дальнейшая карьера моделируются.","en":"Solo participated in a CS2 media tournament with Hooch. In ESPORTS CAREER SIMULATOR his simulated goal is to transfer team decision-making experience to Counter-Strike. Ratings and future career are simulated."},
	{"name":"Nix","role":"ENTRY","base":55,"seed_elo":2300,"age":29,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"Nix участвовал в медийном турнире CS2 в составе Aunkere. В ESPORTS CAREER SIMULATOR его игровая цель — совмещать быстрые решения с терпением в поздних раундах. Рейтинг и дальнейшая карьера моделируются.","en":"Nix participated in a CS2 media tournament with Aunkere. In ESPORTS CAREER SIMULATOR his simulated goal is to balance quick decisions with patience in late rounds. Ratings and future career are simulated."},
	{"name":"yariksupra","role":"SUPPORT","base":57,"seed_elo":2400,"age":24,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"yariksupra участвовал в медийном турнире CS2 в составе Aunkere. В ESPORTS CAREER SIMULATOR его игровая цель — стать незаменимым напарником постоянного дуо. Рейтинг и дальнейшая карьера моделируются.","en":"yariksupra participated in a CS2 media tournament with Aunkere. In ESPORTS CAREER SIMULATOR his simulated goal is to become an indispensable regular duo partner. Ratings and future career are simulated."},
	{"name":"risenHAHA","role":"RIFLER","base":60,"seed_elo":2650,"age":24,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"risenHAHA участвовал в медийном турнире CS2 в составе Aunkere. В ESPORTS CAREER SIMULATOR его игровая цель — выиграть длинную серию матчей без смены роли. Рейтинг и дальнейшая карьера моделируются.","en":"risenHAHA participated in a CS2 media tournament with Aunkere. In ESPORTS CAREER SIMULATOR his simulated goal is to win a long match series without changing roles. Ratings and future career are simulated."},
	{"name":"fiveskill","role":"AWP","base":66,"seed_elo":3000,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"fiveskill участвовал в медийном турнире CS2 в составе Lixx. В ESPORTS CAREER SIMULATOR его игровая цель — добиться стабильности снайперских дуэлей. Рейтинг и дальнейшая карьера моделируются.","en":"fiveskill participated in a CS2 media tournament with Lixx. In ESPORTS CAREER SIMULATOR his simulated goal is to achieve consistency in sniper duels. Ratings and future career are simulated."},
	{"name":"D9D9VOLODYA","role":"IGL","base":61,"seed_elo":2650,"age":27,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"D9D9VOLODYA участвовал в медийном турнире CS2 в составе Lixx. В ESPORTS CAREER SIMULATOR его игровая цель — сформировать дружный микс и вывести его на турнир. Рейтинг и дальнейшая карьера моделируются.","en":"D9D9VOLODYA participated in a CS2 media tournament with Lixx. In ESPORTS CAREER SIMULATOR his simulated goal is to form a cohesive mix and take it to a tournament. Ratings and future career are simulated."},
	{"name":"Karat22","role":"RIFLER","base":57,"seed_elo":2350,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"Karat22 участвовал в медийном турнире CS2 в составе Lixx. В ESPORTS CAREER SIMULATOR его игровая цель — наработать надёжную игру на CT. Рейтинг и дальнейшая карьера моделируются.","en":"Karat22 participated in a CS2 media tournament with Lixx. In ESPORTS CAREER SIMULATOR his simulated goal is to develop dependable CT-side play. Ratings and future career are simulated."},
	{"name":"GUACAMOLEMOLLY","role":"ENTRY","base":51,"seed_elo":2050,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"GUACAMOLEMOLLY участвовал в медийном турнире CS2 в составе GUACAMOLEMOLLY. В ESPORTS CAREER SIMULATOR его игровая цель — набрать соревновательный опыт вне шоу-матчей. Рейтинг и дальнейшая карьера моделируются.","en":"GUACAMOLEMOLLY participated in a CS2 media tournament with GUACAMOLEMOLLY. In ESPORTS CAREER SIMULATOR his simulated goal is to gain competitive experience outside show matches. Ratings and future career are simulated."},
	{"name":"airscape","role":"SUPPORT","base":60,"seed_elo":2550,"age":26,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"airscape участвовал в медийном турнире CS2 в составе GUACAMOLEMOLLY. В ESPORTS CAREER SIMULATOR его игровая цель — построить репутацию через размены и полезные гранаты. Рейтинг и дальнейшая карьера моделируются.","en":"airscape participated in a CS2 media tournament with GUACAMOLEMOLLY. In ESPORTS CAREER SIMULATOR his simulated goal is to build a reputation through trades and useful grenades. Ratings and future career are simulated."},
	{"name":"mbaype","role":"RIFLER","base":52,"seed_elo":2100,"age":23,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-3-cs","source_elo":0,"reference_status":"ESTIMATE","ru":"mbaype участвовал в медийном турнире CS2 в составе GUACAMOLEMOLLY. В ESPORTS CAREER SIMULATOR его игровая цель — найти постоянную позицию на каждой карте. Рейтинг и дальнейшая карьера моделируются.","en":"mbaype participated in a CS2 media tournament with GUACAMOLEMOLLY. In ESPORTS CAREER SIMULATOR his simulated goal is to find a regular position on every map. Ratings and future career are simulated."},
	{"name":"SEREGA PIRAT","role":"IGL","base":46,"seed_elo":1650,"age":31,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"SEREGA PIRAT участвовал в медийном турнире CS2 в составе Skywhywalker. В ESPORTS CAREER SIMULATOR его игровая цель — собрать пати для вечерних каток. Рейтинг и дальнейшая карьера моделируются.","en":"SEREGA PIRAT participated in a CS2 media tournament with Skywhywalker. In ESPORTS CAREER SIMULATOR his simulated goal is to build an evening stack and learn calm round calling. Ratings and future career are simulated."},
	{"name":"RachelR","role":"RIFLER","base":50,"seed_elo":1900,"age":26,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"RachelR участвовал в медийном турнире CS2 в составе Rachel. В ESPORTS CAREER SIMULATOR его игровая цель — подготовить команду к следующему медийному кубку. Рейтинг и дальнейшая карьера моделируются.","en":"RachelR participated in a CS2 media tournament with Rachel. In ESPORTS CAREER SIMULATOR his simulated goal is to prepare a team for the next media cup. Ratings and future career are simulated."},
	{"name":"Dadte","role":"ENTRY","base":49,"seed_elo":1850,"age":24,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"Dadte участвовал в медийном турнире CS2 в составе Rachel. В ESPORTS CAREER SIMULATOR его игровая цель — улучшить первые дуэли без чрезмерного риска. Рейтинг и дальнейшая карьера моделируются.","en":"Dadte participated in a CS2 media tournament with Rachel. In ESPORTS CAREER SIMULATOR his simulated goal is to improve opening duels without excessive risk. Ratings and future career are simulated."},
	{"name":"FpSSS","role":"AWP","base":58,"seed_elo":2400,"age":26,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"FpSSS участвовал в медийном турнире CS2 в составе Rachel. В ESPORTS CAREER SIMULATOR его игровая цель — научиться выигрывать экономные раунды со снайперской винтовкой. Рейтинг и дальнейшая карьера моделируются.","en":"FpSSS participated in a CS2 media tournament with Rachel. In ESPORTS CAREER SIMULATOR his simulated goal is to learn to win economical rounds with the sniper rifle. Ratings and future career are simulated."},
	{"name":"YUNGWAY","role":"SUPPORT","base":45,"seed_elo":1550,"age":24,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"YUNGWAY участвовал в медийном турнире CS2 в составе Rachel. В ESPORTS CAREER SIMULATOR его игровая цель — пройти путь от любительского стака к стабильной пятёрке. Рейтинг и дальнейшая карьера моделируются.","en":"YUNGWAY participated in a CS2 media tournament with Rachel. In ESPORTS CAREER SIMULATOR his simulated goal is to progress from an amateur stack to a stable five. Ratings and future career are simulated."},
	{"name":"Cooman","role":"RIFLER","base":53,"seed_elo":2200,"age":28,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"Cooman участвовал в медийном турнире CS2 в составе Rachel. В ESPORTS CAREER SIMULATOR его игровая цель — отработать взаимодействие с энтри и сократить лишние смерти. Рейтинг и дальнейшая карьера моделируются.","en":"Cooman participated in a CS2 media tournament with Rachel. In ESPORTS CAREER SIMULATOR his simulated goal is to practice entry support and cut unnecessary deaths. Ratings and future career are simulated."},
	{"name":"Bulah","role":"ENTRY","base":54,"seed_elo":2200,"age":23,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"Bulah участвовал в медийном турнире CS2 в составе Shoke. В ESPORTS CAREER SIMULATOR его игровая цель — повторять удачные выходы в разных матчах. Рейтинг и дальнейшая карьера моделируются.","en":"Bulah participated in a CS2 media tournament with Shoke. In ESPORTS CAREER SIMULATOR his simulated goal is to repeat successful entries across different matches. Ratings and future career are simulated."},
	{"name":"leva2k","role":"AWP","base":59,"seed_elo":2500,"age":23,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"leva2k участвовал в медийном турнире CS2 в составе Shoke. В ESPORTS CAREER SIMULATOR его игровая цель — расширить пул карт и уверенно играть на выезде. Рейтинг и дальнейшая карьера моделируются.","en":"leva2k participated in a CS2 media tournament with Shoke. In ESPORTS CAREER SIMULATOR his simulated goal is to expand the map pool and play confidently away. Ratings and future career are simulated."},
	{"name":"Ufenok77","role":"RIFLER","base":56,"seed_elo":2350,"age":24,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"Ufenok77 участвовал в медийном турнире CS2 в составе CS2NEWS. В ESPORTS CAREER SIMULATOR его игровая цель — доказать ценность своей игры против сильных лобби. Рейтинг и дальнейшая карьера моделируются.","en":"Ufenok77 participated in a CS2 media tournament with CS2NEWS. In ESPORTS CAREER SIMULATOR his simulated goal is to prove his value against stronger lobbies. Ratings and future career are simulated."},
	{"name":"relax","role":"SUPPORT","base":60,"seed_elo":2600,"age":26,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"relax участвовал в медийном турнире CS2 в составе CS2NEWS. В ESPORTS CAREER SIMULATOR его игровая цель — стать специалистом по полезной игре в меньшинстве. Рейтинг и дальнейшая карьера моделируются.","en":"relax participated in a CS2 media tournament with CS2NEWS. In ESPORTS CAREER SIMULATOR his simulated goal is to specialize in useful play when outnumbered. Ratings and future career are simulated."},
	{"name":"dyrachyo","role":"ENTRY","base":47,"seed_elo":1750,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"dyrachyo участвовал в медийном турнире CS2 в составе Dyrachyo. В ESPORTS CAREER SIMULATOR его игровая цель — освоить тайминги и выйти на устойчивый уровень FACEIT. Рейтинг и дальнейшая карьера моделируются.","en":"dyrachyo participated in a CS2 media tournament with Dyrachyo. In ESPORTS CAREER SIMULATOR his simulated goal is to learn timings and reach a stable FACEIT level. Ratings and future career are simulated."},
	{"name":"Stariy bog","role":"RIFLER","base":48,"seed_elo":1800,"age":29,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"Stariy bog участвовал в медийном турнире CS2 в составе Dyrachyo. В ESPORTS CAREER SIMULATOR его игровая цель — найти баланс между развлекательной и соревновательной игрой. Рейтинг и дальнейшая карьера моделируются.","en":"Stariy bog participated in a CS2 media tournament with Dyrachyo. In ESPORTS CAREER SIMULATOR his simulated goal is to balance entertaining and competitive play. Ratings and future career are simulated."},
	{"name":"kuertov","role":"SUPPORT","base":48,"seed_elo":1800,"age":28,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/betboom-streamers-battle-cs2-2","source_elo":0,"reference_status":"ESTIMATE","ru":"kuertov участвовал в медийном турнире CS2 в составе OverDrive. В ESPORTS CAREER SIMULATOR его игровая цель — постепенно освоить гранаты и коммуникацию. Рейтинг и дальнейшая карьера моделируются.","en":"kuertov participated in a CS2 media tournament with OverDrive. In ESPORTS CAREER SIMULATOR his simulated goal is to gradually master utility and communication. Ratings and future career are simulated."},
	{"name":"Jamside","role":"RIFLER","base":50,"seed_elo":1900,"age":28,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/streamers-league-1","source_elo":0,"reference_status":"ESTIMATE","ru":"Jamside участвовал в медийном турнире CS2 в составе By_Owl. В ESPORTS CAREER SIMULATOR его игровая цель — подготовить универсальный набор позиций для медийных игр. Рейтинг и дальнейшая карьера моделируются.","en":"Jamside participated in a CS2 media tournament with By_Owl. In ESPORTS CAREER SIMULATOR his simulated goal is to prepare a versatile set of positions for media games. Ratings and future career are simulated."},
	{"name":"rostikfacekid","role":"ENTRY","base":52,"seed_elo":2150,"age":24,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tournaments/cs2/streamers-league-1","source_elo":0,"reference_status":"ESTIMATE","ru":"rostikfacekid участвовал в медийном турнире CS2 в составе Sasavot. В ESPORTS CAREER SIMULATOR его игровая цель — сформировать круг напарников и поднять рейтинг. Рейтинг и дальнейшая карьера моделируются.","en":"rostikfacekid participated in a CS2 media tournament with Sasavot. In ESPORTS CAREER SIMULATOR his simulated goal is to form a regular circle of teammates and raise his rating. Ratings and future career are simulated."},
	{"name":"cArn","role":"IGL","base":67,"seed_elo":2800,"age":41,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"cArn — ветеран Counter-Strike, выступавший за fnatic. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — возглавить молодой дисциплинированный микс. Текущая форма и ELO условные.","en":"cArn is a Counter-Strike veteran who represented fnatic. In the alternate ESPORTS CAREER SIMULATOR career his goal is to lead a young disciplined mix. Current form and Elo are fictional estimates."},
	{"name":"dsn","role":"AWP","base":65,"seed_elo":2700,"age":39,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"dsn — ветеран Counter-Strike, выступавший за fnatic. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — передать опыт чтения карты и вернуть стабильность с AWP. Текущая форма и ELO условные.","en":"dsn is a Counter-Strike veteran who represented fnatic. In the alternate ESPORTS CAREER SIMULATOR career his goal is to share map-reading experience and regain AWP consistency. Current form and Elo are fictional estimates."},
	{"name":"RobbaN","role":"IGL","base":66,"seed_elo":2850,"age":40,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"RobbaN — ветеран Counter-Strike, выступавший за SK Gaming. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — проверить опыт капитана против нового поколения. Текущая форма и ELO условные.","en":"RobbaN is a Counter-Strike veteran who represented SK Gaming. In the alternate ESPORTS CAREER SIMULATOR career his goal is to test leadership experience against the new generation. Current form and Elo are fictional estimates."},
	{"name":"walle","role":"AWP","base":64,"seed_elo":2650,"age":40,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"walle — ветеран Counter-Strike, выступавший за SK Gaming. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — воссоздать чувство дистанции в новой версии игры. Текущая форма и ELO условные.","en":"walle is a Counter-Strike veteran who represented SK Gaming. In the alternate ESPORTS CAREER SIMULATOR career his goal is to rebuild his sense of distance in the new version. Current form and Elo are fictional estimates."},
	{"name":"allen","role":"RIFLER","base":62,"seed_elo":2550,"age":39,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"allen — ветеран Counter-Strike, выступавший за SK Gaming. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — найти стабильное место в составе без гонки за статистикой. Текущая форма и ELO условные.","en":"allen is a Counter-Strike veteran who represented SK Gaming. In the alternate ESPORTS CAREER SIMULATOR career his goal is to find a stable roster position without chasing statistics. Current form and Elo are fictional estimates."},
	{"name":"Tentpole","role":"SUPPORT","base":63,"seed_elo":2600,"age":40,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"Tentpole — ветеран Counter-Strike, выступавший за SK Gaming. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — усилить команду за счёт разменов и позиционной игры. Текущая форма и ELO условные.","en":"Tentpole is a Counter-Strike veteran who represented SK Gaming. In the alternate ESPORTS CAREER SIMULATOR career his goal is to make a team stronger through trades and positioning. Current form and Elo are fictional estimates."},
	{"name":"fisker","role":"RIFLER","base":58,"seed_elo":2300,"age":43,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/17499/cs-legends-in-throwback-tournament","source_elo":0,"reference_status":"ESTIMATE","ru":"fisker — ветеран Counter-Strike, выступавший за SK Gaming. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — вернуться к любительским LAN и проверить себя. Текущая форма и ELO условные.","en":"fisker is a Counter-Strike veteran who represented SK Gaming. In the alternate ESPORTS CAREER SIMULATOR career his goal is to return to amateur LANs and test himself. Current form and Elo are fictional estimates."},
	{"name":"vilden","role":"AWP","base":59,"seed_elo":2350,"age":42,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/298/wsvg-uk","source_elo":0,"reference_status":"ESTIMATE","ru":"vilden — ветеран Counter-Strike, выступавший за SK Gaming. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — освоить новые углы и не полагаться на старые привычки. Текущая форма и ELO условные.","en":"vilden is a Counter-Strike veteran who represented SK Gaming. In the alternate ESPORTS CAREER SIMULATOR career his goal is to learn new angles rather than rely on old habits. Current form and Elo are fictional estimates."},
	{"name":"zet","role":"ENTRY","base":65,"seed_elo":2750,"age":39,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"zet — ветеран Counter-Strike, выступавший за SK Gaming. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — научиться навязывать темп молодым соперникам. Текущая форма и ELO условные.","en":"zet is a Counter-Strike veteran who represented SK Gaming. In the alternate ESPORTS CAREER SIMULATOR career his goal is to dictate the pace against younger opponents. Current form and Elo are fictional estimates."},
	{"name":"gob b","role":"IGL","base":70,"seed_elo":3000,"age":38,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1487/eswc-masters-updates","source_elo":0,"reference_status":"ESTIMATE","ru":"gob b — ветеран Counter-Strike, выступавший за mousesports. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — создать тактическую систему для игроков с разным опытом. Текущая форма и ELO условные.","en":"gob b is a Counter-Strike veteran who represented mousesports. In the alternate ESPORTS CAREER SIMULATOR career his goal is to create a tactical system for players with different experience levels. Current form and Elo are fictional estimates."},
	{"name":"Kapio","role":"RIFLER","base":61,"seed_elo":2500,"age":40,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1487/eswc-masters-updates","source_elo":0,"reference_status":"ESTIMATE","ru":"Kapio — ветеран Counter-Strike, выступавший за mousesports. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — доказать, что позиция компенсирует потерю скорости. Текущая форма и ELO условные.","en":"Kapio is a Counter-Strike veteran who represented mousesports. In the alternate ESPORTS CAREER SIMULATOR career his goal is to prove positioning can compensate for reduced speed. Current form and Elo are fictional estimates."},
	{"name":"Tixo","role":"ENTRY","base":63,"seed_elo":2600,"age":39,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1487/eswc-masters-updates","source_elo":0,"reference_status":"ESTIMATE","ru":"Tixo — ветеран Counter-Strike, выступавший за mousesports. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — подготовить надёжные выходы под современный тайминг. Текущая форма и ELO условные.","en":"Tixo is a Counter-Strike veteran who represented mousesports. In the alternate ESPORTS CAREER SIMULATOR career his goal is to prepare dependable entries for modern timings. Current form and Elo are fictional estimates."},
	{"name":"ave","role":"IGL","base":65,"seed_elo":2700,"age":38,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"ave — ветеран Counter-Strike, выступавший за mTw. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — вырастить состав, принимающий решения как единое целое. Текущая форма и ELO условные.","en":"ave is a Counter-Strike veteran who represented mTw. In the alternate ESPORTS CAREER SIMULATOR career his goal is to develop a roster that makes decisions as a unit. Current form and Elo are fictional estimates."},
	{"name":"zonic","role":"IGL","base":72,"seed_elo":3100,"age":39,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"zonic — ветеран Counter-Strike, выступавший за mTw. В ESPORTS CAREER SIMULATOR он тренирует Falcons и отвечает за подготовку команды к матчам. Текущая форма и ELO условные.","en":"zonic is a Counter-Strike veteran who represented mTw. In the alternate ESPORTS CAREER SIMULATOR career his goal is to transfer coaching logic into personal match practice. Current form and Elo are fictional estimates."},
	{"name":"trace","role":"RIFLER","base":69,"seed_elo":2950,"age":35,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"trace — ветеран Counter-Strike, выступавший за XLBet.ATS. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — вернуть уверенность в индивидуальных дуэлях. Текущая форма и ELO условные.","en":"trace is a Counter-Strike veteran who represented XLBet.ATS. In the alternate ESPORTS CAREER SIMULATOR career his goal is to regain confidence in individual duels. Current form and Elo are fictional estimates."},
	{"name":"Sunde","role":"AWP","base":63,"seed_elo":2600,"age":37,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1849/eps-scandinavia-ready-to-set-off","source_elo":0,"reference_status":"ESTIMATE","ru":"Sunde — ветеран Counter-Strike, выступавший за mTw. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — создать систему снайперских позиций на новом пуле карт. Текущая форма и ELO условные.","en":"Sunde is a Counter-Strike veteran who represented mTw. In the alternate ESPORTS CAREER SIMULATOR career his goal is to build a sniper position system on the new map pool. Current form and Elo are fictional estimates."},
	{"name":"starix","role":"SUPPORT","base":70,"seed_elo":3000,"age":38,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/8383/copenhagen-games-updates-seeds","source_elo":0,"reference_status":"ESTIMATE","ru":"starix — ветеран Counter-Strike, выступавший за Natus Vincere. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — объединить опыт старой сцены с гранатами CS2. Текущая форма и ELO условные.","en":"starix is a Counter-Strike veteran who represented Natus Vincere. In the alternate ESPORTS CAREER SIMULATOR career his goal is to combine old-scene experience with CS2 utility. Current form and Elo are fictional estimates."},
	{"name":"B1ad3","role":"IGL","base":72,"seed_elo":3050,"age":39,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/1264/seedings-for-sec-2008","source_elo":0,"reference_status":"ESTIMATE","ru":"B1ad3 — ветеран Counter-Strike, выступавший за Ukraine (SEC 2008). В ESPORTS CAREER SIMULATOR он тренирует Natus Vincere и готовит команду к равным матчам. Текущая форма и ELO условные.","en":"B1ad3 is a Counter-Strike veteran who represented Ukraine (SEC 2008). In the alternate ESPORTS CAREER SIMULATOR career his goal is to test how preparation decides evenly matched games. Current form and Elo are fictional estimates."},
	{"name":"cogu","role":"AWP","base":67,"seed_elo":2850,"age":40,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/864/gamegune-2007-seeds-and-groups","source_elo":0,"reference_status":"ESTIMATE","ru":"cogu — ветеран Counter-Strike, выступавший за mibr. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — показать молодым снайперам ценность терпения. Текущая форма и ELO условные.","en":"cogu is a Counter-Strike veteran who represented mibr. In the alternate ESPORTS CAREER SIMULATOR career his goal is to show younger AWPers the value of patience. Current form and Elo are fictional estimates."},
	{"name":"fnx","role":"RIFLER","base":72,"seed_elo":3150,"age":36,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/news/19562/top-20-players-of-2016-fnx-19","source_elo":0,"reference_status":"ESTIMATE","ru":"fnx — ветеран Counter-Strike, выступавший за mibr. В альтернативной карьере ESPORTS CAREER SIMULATOR его цель — вернуть соревновательную стабильность и стать опорой состава. Текущая форма и ELO условные.","en":"fnx is a Counter-Strike veteran who represented mibr. In the alternate ESPORTS CAREER SIMULATOR career his goal is to restore competitive consistency and anchor a roster. Current form and Elo are fictional estimates."},
	{"name":"LateShiftRU","role":"SUPPORT","base":43,"seed_elo":1450,"age":31,"category":"FACEIT","talent":"ORDINARY","ru":"LateShiftRU — вымышленный игрок. Работает посменно на складе и играет после полуночи. Записывает удачные флешки в тетрадь; мечтает собрать постоянное дуо.","en":"LateShiftRU is a fictional player. Works warehouse shifts and plays after midnight. Writes down useful flashes and hopes to form a regular duo."},
	{"name":"Mikrovolt","role":"RIFLER","base":35,"seed_elo":1050,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"Mikrovolt — вымышленный игрок. Учится на электрика и собирает компьютер из подержанных деталей. Хочет добраться до шестого уровня без покупки нового железа.","en":"Mikrovolt is a fictional player. Studies electrical work and builds a PC from used parts. Wants to reach level six without buying new hardware."},
	{"name":"BeregLAN","role":"IGL","base":52,"seed_elo":1900,"age":35,"category":"FACEIT","talent":"ORDINARY","ru":"BeregLAN — вымышленный игрок. В юности участвовал в локальных LAN в районном клубе. Вернулся к игре ради друзей, любит обсуждать тактику после матча.","en":"BeregLAN is a fictional player. Played local LANs at a neighborhood club in his youth. Returned for friends and enjoys discussing tactics after matches."},
	{"name":"MokkaRush","role":"ENTRY","base":46,"seed_elo":1600,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"MokkaRush — вымышленный игрок. Работает бариста, тренирует первые дуэли между сменами. Хочет выигрывать выходы не только за счёт скорости, но и за счёт тайминга.","en":"MokkaRush is a fictional player. Works as a barista and practices opening fights between shifts. Wants to win entries through timing as well as speed."},
	{"name":"NorthHarbor","role":"AWP","base":57,"seed_elo":2250,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"NorthHarbor — вымышленный игрок. Инженер из портового города предпочитает короткие вечерние сессии. Снайперские позиции учит по демкам.","en":"NorthHarbor is a fictional player. An engineer from a port city prefers short evening sessions. Studies sniper positions in demos rather than taking advice from strangers."},
	{"name":"Kedr42","role":"RIFLER","base":29,"seed_elo":780,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"Kedr42 — вымышленный игрок. Первую мышку купил на деньги с летней подработки. Учится контролировать спрей и мечтает сыграть первый настоящий микс-турнир.","en":"Kedr42 is a fictional player. Bought his first mouse with summer-job money. Is learning spray control and dreams of playing his first real mix tournament."},
	{"name":"VektorDad","role":"SUPPORT","base":40,"seed_elo":1250,"age":38,"category":"FACEIT","talent":"ORDINARY","ru":"VektorDad — вымышленный игрок. Отец двоих детей, заходит в игру после семейных дел. Ценит спокойных напарников и никогда не ставит рейтинг выше совместного вечера.","en":"VektorDad is a fictional player. A father of two who plays after family responsibilities. Values calm teammates and never puts rating above a good evening together."},
	{"name":"RustyReactor","role":"ENTRY","base":38,"seed_elo":1150,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"RustyReactor — вымышленный игрок. Бывший игрок школьной команды несколько лет не играл в CS. Пытается вернуть реакцию, но тренируется только по выходным.","en":"RustyReactor is a fictional player. A former school-team player returning after years away. Tries to regain reaction speed but only practices on weekends."},
	{"name":"SnegPilot","role":"AWP","base":50,"seed_elo":1850,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"SnegPilot — вымышленный игрок. Увлекается авиацией и любит точность. Собирает таблицу первых выстрелов, чтобы перестать проигрывать одни и те же дуэли.","en":"SnegPilot is a fictional player. An aviation enthusiast who likes precision. Tracks opening shots to stop losing the same duels."},
	{"name":"QuietSignal","role":"IGL","base":44,"seed_elo":1480,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"QuietSignal — вымышленный игрок. Работает в технической поддержке, привык объяснять сложное простыми словами. В игре учится отдавать короткие команды без лишнего шума.","en":"QuietSignal is a fictional player. Works in technical support and explains difficult things simply. Is learning to give short calls without unnecessary chatter."},
	{"name":"BublikPrime","role":"RIFLER","base":33,"seed_elo":920,"age":18,"category":"FACEIT","talent":"ORDINARY","ru":"BublikPrime — вымышленный игрок. Студент первого курса копит на нормальные наушники. Играет ради компании, но постепенно втягивается в тренировку механики.","en":"BublikPrime is a fictional player. A first-year student saving for decent headphones. Started for company but is getting interested in mechanical practice."},
	{"name":"MinskPixel","role":"SUPPORT","base":48,"seed_elo":1750,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"MinskPixel — вымышленный игрок. Дизайнер интерфейсов из Минска привык замечать мелкие детали. Помогает друзьям продумывать раскидки и проверяет каждую новую позицию.","en":"MinskPixel is a fictional player. A UI designer from Minsk who notices small details. Helps friends plan utility and tests each new position."},
	{"name":"TrainNo7","role":"AWP","base":37,"seed_elo":1120,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"TrainNo7 — вымышленный игрок. Работает в железнодорожной отрасли и играет нерегулярно. Не любит длинный гринд, зато разбирает ошибки перед следующей сессией.","en":"TrainNo7 is a fictional player. Works in the railway industry and plays irregularly. Dislikes long grinds but reviews mistakes before the next session."},
	{"name":"CitrusPing","role":"ENTRY","base":53,"seed_elo":2000,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"CitrusPing — вымышленный игрок. Переехал учиться в другой город и через FACEIT нашёл компанию. Хочет попасть в сильный студенческий состав, не бросая учёбу.","en":"CitrusPing is a fictional player. Moved to study in another city and found friends through FACEIT. Wants a strong student roster without giving up his studies."},
	{"name":"BirchSmoke","role":"SUPPORT","base":56,"seed_elo":2200,"age":28,"category":"FACEIT","talent":"ORDINARY","ru":"BirchSmoke — вымышленный игрок. По профессии повар, любит точную последовательность действий. Его любимая часть игры — подготовить тиммейту безопасный выход на плент.","en":"BirchSmoke is a fictional player. A cook who values precise sequences. His favorite part of the game is setting up a teammate's safe site entry."},
	{"name":"OrbitCourier","role":"RIFLER","base":41,"seed_elo":1350,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"OrbitCourier — вымышленный игрок. Днём развозит заказы, вечером играет два-три матча. Следит за усталостью и считает регулярность полезнее марафонов.","en":"OrbitCourier is a fictional player. Delivers orders by day and plays two or three matches at night. Tracks fatigue and values regular practice over marathons."},
	{"name":"BrickByBrick","role":"IGL","base":55,"seed_elo":2100,"age":33,"category":"FACEIT","talent":"ORDINARY","ru":"BrickByBrick — вымышленный игрок. Строитель, привык работать в бригаде. В FACEIT ищет людей, готовых слушать друг друга, и ведёт заметки по экономике.","en":"BrickByBrick is a fictional player. A construction worker accustomed to working in crews. Seeks communicative teammates and keeps notes on round economy."},
	{"name":"FikaAim","role":"RIFLER","base":62,"seed_elo":2600,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"FikaAim — вымышленный игрок. Шведский студент увлекается локальными турнирами. Сильнее всего играет короткими сериями, пока сохраняет концентрацию на каждой дуэли.","en":"FikaAim is a fictional player. A Swedish student interested in local tournaments. Performs best in short focused sessions rather than long grinding marathons."},
	{"name":"PragaNight","role":"AWP","base":47,"seed_elo":1650,"age":30,"category":"FACEIT","talent":"ORDINARY","ru":"PragaNight — вымышленный игрок. Чешский системный администратор играет вечером после работы. Собирает коллекцию демок и хочет освоить больше карт, чем привычные две.","en":"PragaNight is a fictional player. A Czech system administrator who plays after work. Collects demos and wants to expand beyond his usual two maps."},
	{"name":"BalkanByte","role":"ENTRY","base":58,"seed_elo":2350,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"BalkanByte — вымышленный игрок. Болгарский программист впервые попробовал командную игру в университетском клубе. Учится переносить механику в командную систему.","en":"BalkanByte is a fictional player. A Bulgarian programmer who tried team play at a university club. Is learning to fit strong mechanics into a team system."},
	{"name":"RigaAnchor","role":"SUPPORT","base":49,"seed_elo":1800,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"RigaAnchor — вымышленный игрок. Латвийский фотограф привык наблюдать за деталями. В CS предпочитает защищать плент, но хочет действовать увереннее на атаке.","en":"RigaAnchor is a fictional player. A Latvian photographer who observes details. Prefers holding sites and wants to become more confident on attack."},
	{"name":"CairoFlick","role":"AWP","base":51,"seed_elo":1900,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"CairoFlick — вымышленный игрок. Египетский студент играет с друзьями в европейском регионе. Постоянно работает над точностью первого выстрела в коротких тренировках.","en":"CairoFlick is a fictional player. An Egyptian student playing with friends in the European region. Works on first-shot accuracy in short sessions."},
	{"name":"HelsinkiIce","role":"IGL","base":60,"seed_elo":2450,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"HelsinkiIce — вымышленный игрок. Финский специалист по логистике любит заранее планировать маршрут. Составляет простые схемы для миксов и учится не перегружать команду информацией.","en":"HelsinkiIce is a fictional player. A Finnish logistics specialist who plans routes ahead. Makes simple mix tactics and learns not to overload teammates with information."},
	{"name":"WarsawTape","role":"RIFLER","base":54,"seed_elo":2050,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"WarsawTape — вымышленный игрок. Польский монтажёр делает нарезки матчей. Его задача — найти повторяющиеся ошибки, а не собрать только красивые моменты.","en":"WarsawTape is a fictional player. A Polish video editor who makes clips from his matches. Wants to find recurring mistakes rather than collect highlights."},
	{"name":"LyonTempo","role":"ENTRY","base":45,"seed_elo":1500,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"LyonTempo — вымышленный игрок. Французский студент музыкального колледжа привык к ритму и паузам. В игре пробует менять темп выхода и перестать спешить.","en":"LyonTempo is a fictional player. A French music student accustomed to rhythm and pauses. Practices changing entry pace rather than rushing every round."},
	{"name":"TallinnCache","role":"SUPPORT","base":42,"seed_elo":1400,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"TallinnCache — вымышленный игрок. Эстонский тестировщик записывает каждую полезную гранату. Предпочитает спокойные пати и радуется, когда новая схема срабатывает на практике.","en":"TallinnCache is a fictional player. An Estonian tester who records useful grenades. Prefers calm stacks and enjoys seeing a new setup work."},
	{"name":"LisboaLurk","role":"RIFLER","base":50,"seed_elo":1850,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"LisboaLurk — вымышленный игрок. Португальский работник гостиницы часто играет поздно. Любит контролировать пространство на карте и ищет друзей с таким же графиком.","en":"LisboaLurk is a fictional player. A Portuguese hotel worker who often plays late. Likes controlling map space and seeks friends with a similar schedule."},
	{"name":"IstanbulKite","role":"AWP","base":63,"seed_elo":2700,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"IstanbulKite — вымышленный игрок. Турецкий студент много времени уделяет тренировкам со снайперской винтовкой. Его цель — стать надёжным игроком в постоянном миксе.","en":"IstanbulKite is a fictional player. A Turkish student who spends time practicing sniper rifles. Wants to become a reliable member of a regular mix."},
	{"name":"TbilisiEcho","role":"ENTRY","base":48,"seed_elo":1750,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"TbilisiEcho — вымышленный игрок. Грузинский любитель баскетбола любит быстрые командные действия. В CS учится не отрываться от тиммейтов при выходе на плент.","en":"TbilisiEcho is a fictional player. A Georgian basketball fan who likes quick teamwork. Learns not to lose contact with teammates during entries."},
	{"name":"AlmatyDune","role":"RIFLER","base":59,"seed_elo":2400,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"AlmatyDune — вымышленный игрок. Казахстанский студент начинал в компьютерном клубе. Теперь готовится к небольшим турнирам и старается сохранять учебный график.","en":"AlmatyDune is a fictional player. A Kazakh student who started in a computer club. Prepares for small tournaments while maintaining his study schedule."},
	{"name":"OsloAnchor","role":"SUPPORT","base":52,"seed_elo":1950,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"OsloAnchor — вымышленный игрок. Норвежский электромонтажник предпочитает редкие, но качественные катки. Друзья ценят его готовность занимать неудобные позиции.","en":"OsloAnchor is a fictional player. A Norwegian electrical installer who prefers fewer high-quality matches. Friends value his willingness to take difficult positions."},
	{"name":"BakuWave","role":"RIFLER","base":39,"seed_elo":1200,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"BakuWave — вымышленный игрок. Азербайджанский студент освоил игру вместе с соседом. Пока чаще играет на двух картах и постепенно расширяет пул тренировками.","en":"BakuWave is a fictional player. An Azerbaijani student who learned the game with a neighbor. Mostly plays two maps and gradually expands the pool through practice."},
	{"name":"DublinRound","role":"IGL","base":47,"seed_elo":1680,"age":28,"category":"FACEIT","talent":"ORDINARY","ru":"DublinRound — вымышленный игрок. Ирландский специалист по продажам любит играть с людьми из разных стран. Учится подбирать короткие понятные команды для международных пати.","en":"DublinRound is a fictional player. An Irish sales specialist who enjoys international stacks. Learns to make short, clear calls for teammates from different countries."},
	{"name":"RomaReplay","role":"AWP","base":55,"seed_elo":2100,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"RomaReplay — вымышленный игрок. Итальянский любитель старых версий CS вернулся в игру через друзей. Хочет перестать занимать позиции, которые работали много лет назад.","en":"RomaReplay is a fictional player. An Italian fan of older CS versions returning through friends. Wants to stop automatically using positions that worked years ago."},
	{"name":"ZagrebTape","role":"ENTRY","base":36,"seed_elo":1080,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"ZagrebTape — вымышленный игрок. Хорватский студент только начинает разбираться в командной игре. Его цель — научиться обмениваться информацией после первой дуэли.","en":"ZagrebTape is a fictional player. A Croatian student beginning to understand team play. Wants to share useful information after the opening fight."},
	{"name":"BrnoCircuit","role":"RIFLER","base":44,"seed_elo":1470,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"BrnoCircuit — вымышленный игрок. Чешский радиолюбитель собрал компьютер своими руками. Настраивает чувствительность постепенно и проверяет изменения серией тренировок.","en":"BrnoCircuit is a fictional player. A Czech electronics hobbyist who built his PC. Changes sensitivity gradually and tests each adjustment in practice."},
	{"name":"SofiaQueue","role":"SUPPORT","base":34,"seed_elo":980,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"SofiaQueue — вымышленный игрок. Болгарский студент играет по вечерам после занятий. Пока не ставит целью высокий ELO и прежде всего ищет приятную компанию.","en":"SofiaQueue is a fictional player. A Bulgarian student playing after classes. Is not chasing high Elo yet and mainly seeks enjoyable company."},
	{"name":"RostovKotel","role":"IGL","base":46,"seed_elo":1580,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"RostovKotel — вымышленный игрок. Мастер по ремонту техники, любит принимать решения в сложных ситуациях. Старается объяснять план до начала раунда, а не после ошибки.","en":"RostovKotel is a fictional player. A repair technician who likes solving difficult situations. Tries to explain the plan before a round, not after a mistake."},
	{"name":"UralBhop","role":"ENTRY","base":65,"seed_elo":2950,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"UralBhop — вымышленный игрок. Вырос на серверах движения и давно тренирует механику. Хочет освоить командную игру, чтобы скорость перестала быть единственным преимуществом.","en":"UralBhop is a fictional player. Grew up on movement servers and has practiced mechanics for years. Wants team play to complement speed rather than depend on it alone."},
	{"name":"KazanFrames","role":"RIFLER","base":61,"seed_elo":2550,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"KazanFrames — вымышленный игрок. Молодой инженер привык анализировать измерения и ведёт историю своего ADR. Мечтает попробовать открытые квалификации с постоянной пятёркой.","en":"KazanFrames is a fictional player. A young engineer who tracks his ADR. Dreams of attempting open qualifiers with a regular five instead of relying on solo matches."},
	{"name":"VolgaRetake","role":"SUPPORT","base":64,"seed_elo":2800,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"VolgaRetake — вымышленный игрок. Начинал с ретейк-серверов, где научился быстро разменивать напарников. Теперь тренирует первые минуты раунда, которых раньше избегал.","en":"VolgaRetake is a fictional player. Started on retake servers and learned quick trades. Now practices the early part of rounds that he previously avoided."},
	{"name":"BorealAim","role":"AWP","base":68,"seed_elo":3100,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"BorealAim — вымышленный игрок. Сильный любитель из северного города работает над одинаковой подготовкой к каждому матчу. Ищет команду, готовую к регулярным тренировкам.","en":"BorealAim is a fictional player. A strong amateur from a northern city working on consistent match preparation. Seeks a team willing to practice regularly."},
	{"name":"YantarMix","role":"IGL","base":58,"seed_elo":2300,"age":28,"category":"FACEIT","talent":"ORDINARY","ru":"YantarMix — вымышленный игрок. Раньше организовывал небольшие онлайн-кубки для знакомых. Теперь хочет сам попробовать себя в роли капитана амбициозного состава.","en":"YantarMix is a fictional player. Used to organize small online cups for acquaintances. Now wants to captain an ambitious roster himself."},
	{"name":"MetroClutch","role":"RIFLER","base":27,"seed_elo":650,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"MetroClutch — вымышленный игрок. Установил CS совсем недавно по совету друга из общежития. Учится различать экономические раунды и отмечает каждую маленькую победу.","en":"MetroClutch is a fictional player. Recently installed CS after a dorm friend's recommendation. Is learning economy rounds and celebrates small improvements."},
	{"name":"Hlebnik","role":"SUPPORT","base":24,"seed_elo":480,"age":37,"category":"FACEIT","talent":"ORDINARY","ru":"Hlebnik — вымышленный игрок. Работает в пекарне и играет пару часов по выходным. Не гонится за уровнем, но старается поддерживать партнёров даже при большом счёте не в свою пользу.","en":"Hlebnik is a fictional player. Works in a bakery and plays a few hours on weekends. Is not chasing levels but supports teammates even in a heavy loss."},
	{"name":"OwlWorkshop","role":"AWP","base":30,"seed_elo":820,"age":41,"category":"FACEIT","talent":"ORDINARY","ru":"OwlWorkshop — вымышленный игрок. Владелец небольшой мастерской вспомнил старые компьютерные игры. Привыкает к современной версии CS и ставит целью уверенно провести десять матчей подряд.","en":"OwlWorkshop is a fictional player. A small workshop owner who rediscovered old computer games. Is adjusting to modern CS and aims to play ten confident matches in a row."},
	{"name":"SteppeMouse","role":"ENTRY","base":57,"seed_elo":2250,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"SteppeMouse — вымышленный игрок. Играет из небольшого города, где трудно найти локальную команду. Через FACEIT хочет познакомиться с единомышленниками и набраться опыта.","en":"SteppeMouse is a fictional player. Plays from a small city with few local teams. Wants to meet like-minded players and gain experience through FACEIT."},
	{"name":"TapeMeasure","role":"IGL","base":38,"seed_elo":1180,"age":43,"category":"FACEIT","talent":"ORDINARY","ru":"TapeMeasure — вымышленный игрок. Бывший любитель CS 1.6 теперь играет ради общения с друзьями. Предпочитает понятные планы, но не стремится соревноваться с профессионалами.","en":"TapeMeasure is a fictional player. A former CS 1.6 amateur who now plays to socialize. Prefers clear plans without aspiring to compete with professionals."},
	{"name":"NeonRepair","role":"RIFLER","base":66,"seed_elo":3000,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"NeonRepair — вымышленный игрок. Мастер по ремонту компьютеров знает, как важна стабильная система. Тренируется короткими блоками и хочет сыграть первый серьёзный турнир.","en":"NeonRepair is a fictional player. A computer repair technician who values stable equipment. Practices in short blocks and wants to enter his first serious tournament."},
	{"name":"MidnightTutor","role":"SUPPORT","base":55,"seed_elo":2080,"age":30,"category":"FACEIT","talent":"ORDINARY","ru":"MidnightTutor — вымышленный игрок. Преподаватель заканчивает работу поздно и тренируется в ночных лобби. Любит помогать менее опытным напарникам и разбирать спорные раунды без ссор.","en":"MidnightTutor is a fictional player. A teacher who finishes work late and practices in night lobbies. Enjoys helping less experienced teammates and reviewing disputed rounds calmly."},
	{"name":"EvilArthas","role":"RIFLER","base":50,"seed_elo":650,"age":30,"category":"STREAMER","talent":"PRODIGY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","ru":"EvilArthas — игровая интерпретация образа Папича, а не документальная биография. В мире ESPORTS CAREER SIMULATOR это 30-летний стример-одиночка со слабой стрельбой, хорошим пониманием игры и холодной головой в клатчах. Начинает новый аккаунт с 650 ELO, не нуждается в признании команд и редко принимает приглашения. Уважение заслуживают сильная игра и ненавязчивое общение; возраст ограничивает дальнейший рост. Его цель — доказать, что индивидуального мастерства достаточно, чтобы подняться в рейтинге.","en":"EvilArthas is a fictional ESPORTS CAREER SIMULATOR character inspired by the streamer persona, not a factual biography. At age 30 he opens a fresh 650 Elo account with weak aim, solid game sense and composure in clutches. He prefers solo queue, rarely accepts invitations and values strong play over status. His age limits further improvement; his goal is to climb by his own skill."},
	{"name":"pronax","role":"IGL","base":74.6,"seed_elo":2700,"age":34,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/Pronax","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[63,58,65,66,72,88,83,85,89,77],"caps":[66,61,68,69,75,89,87,89,89,81],"maps":[73,84,68,85,65],"consistency":84,"potential":77.6,"style":"Тактический дирижёр"},"ru":"Маркус Валльстен был капитаном fnatic в эпоху трёх побед на Major (DreamHack Winter 2013, Katowice и Cologne 2015). После fnatic участвовал в создании GODSENT. В ESPORTS CAREER SIMULATOR он возвращается как опытный свободный агент: сильнее всего в чтении соперника и координации, но уже не столь быстр в дуэлях.","en":"Markus Wallstén led fnatic during its three Major victories at DreamHack Winter 2013, Katowice 2015 and Cologne 2015, then helped establish GODSENT. In ESPORTS CAREER SIMULATOR he returns as an experienced free agent, relying on reads and coordination rather than youthful reactions."},
	{"name":"friberg","role":"ENTRY","base":77,"seed_elo":2950,"age":34,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/Friberg","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[76,69,81,73,79,80,78,76,80,78],"caps":[79,72,84,76,82,84,82,80,84,82],"maps":[76,89,70,79,70],"consistency":80,"potential":80,"style":"Первый контакт"},"ru":"Адам Фриберг прославился в NiP, участвовал в их серии из 87 победных LAN-карт и выиграл ESL One Cologne 2014. Позднее выступал за OpTic, Heroic и Dignitas. В ESPORTS CAREER SIMULATOR его игровой образ — опытный энтри, особенно полезный при открытии раунда на Inferno.","en":"Adam Friberg rose to prominence with NiP during its 87-map LAN winning streak and won ESL One Cologne 2014. He later represented OpTic, Heroic and Dignitas. His simulated comeback in ESPORTS CAREER SIMULATOR emphasizes opening engagements and experience on Inferno."},
	{"name":"Xizt","role":"IGL","base":76.4,"seed_elo":2750,"age":34,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/Xizt","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[65,62,70,68,72,89,87,83,89,79],"caps":[68,65,73,71,75,89,89,87,89,83],"maps":[77,83,72,86,68],"consistency":86,"potential":79.4,"style":"Холодный капитан"},"ru":"Ричард Ландстрём выступал за fnatic и возглавлял знаменитый состав NiP, выигравший ESL One Cologne 2014. В дальнейшем перешёл к тренерской работе. В ESPORTS CAREER SIMULATOR он тренирует Ninjas in Pyjamas, уделяя особое внимание дисциплине и позиционным решениям.","en":"Richard Landström played for fnatic and led the famous NiP roster that won ESL One Cologne 2014, later moving into coaching. In ESPORTS CAREER SIMULATOR his alternative playing career focuses on leadership, discipline and positioning instead of raw mechanical speed."},
	{"name":"Happy","role":"IGL","base":77.8,"seed_elo":2950,"age":34,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/Happy","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[76,67,75,68,82,87,88,74,76,85],"caps":[79,70,78,71,85,89,89,78,80,89],"maps":[87,80,72,76,71],"consistency":77,"potential":80.8,"style":"Капитан-люркер"},"ru":"Венсан Сервони Шопенгауэр прошёл путь из Counter-Strike: Source во французскую элиту CS:GO. С LDLC выиграл DreamHack Winter 2014, а с EnVyUs — DreamHack Open Cluj-Napoca 2015. В ESPORTS CAREER SIMULATOR он остаётся тактическим ветераном, чья сильная сторона — поздние обходы и клатчи.","en":"Vincent Cervoni Schopenhauer progressed from Counter-Strike: Source to the French CS:GO elite. He won DreamHack Winter 2014 with LDLC and DreamHack Open Cluj-Napoca 2015 with EnVyUs. His simulated return in ESPORTS CAREER SIMULATOR highlights lurking, late-round reads and clutch play."},
	{"name":"NBK-","role":"SUPPORT","base":80.9,"seed_elo":3250,"age":31,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/NBK-","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[79,73,81,74,80,84,86,88,84,80],"caps":[82,76,84,77,83,88,89,89,88,84],"maps":[83,85,79,84,76],"consistency":86,"potential":83.9,"style":"Универсальный саппорт"},"ru":"Натан Шмитт выступал за VeryGames, Titan, LDLC, EnVyUs и Vitality. Дважды выигрывал Major — DreamHack Winter 2014 и Cluj-Napoca 2015. В ESPORTS CAREER SIMULATOR он моделируется как универсальный ветеран: полезен в поддержке, обороне и работе с гранатами, способен закрывать разные роли.","en":"Nathan Schmitt represented VeryGames, Titan, LDLC, EnVyUs and Vitality. He won two Majors, DreamHack Winter 2014 and Cluj-Napoca 2015. In ESPORTS CAREER SIMULATOR his simulated profile is a versatile veteran, effective in support, defensive positions and utility-heavy roles."},
	{"name":"RpK","role":"RIFLER","base":77.1,"seed_elo":2950,"age":36,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/RpK","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[77,65,84,66,82,81,83,77,74,82],"caps":[80,68,87,69,85,85,87,81,78,86],"maps":[78,88,73,82,72],"consistency":88,"potential":80.1,"style":"Надёжный якорь"},"ru":"Седрик Гипуи известен по выступлениям за VeryGames в Counter-Strike: Source, а позднее за Titan, G2, EnVyUs и Vitality в CS:GO. Получил прозвище Le Tank. В ESPORTS CAREER SIMULATOR его возвращение опирается на стабильную защиту точки, контроль спрея и опыт, а не на бесконечный рост механики.","en":"Cédric Guipouy was known for VeryGames in Counter-Strike: Source and later represented Titan, G2, EnVyUs and Vitality in CS:GO. Nicknamed Le Tank, his simulated comeback in ESPORTS CAREER SIMULATOR relies on anchoring, spray control and experience rather than unlimited mechanical growth."},
	{"name":"Skadoodle","role":"AWP","base":78.6,"seed_elo":3200,"age":32,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/Skadoodle","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[84,77,65,73,85,82,85,75,74,86],"caps":[87,80,68,76,88,86,89,79,78,89],"maps":[87,83,74,79,75],"consistency":82,"potential":81.6,"style":"Снайпер решающих раундов"},"ru":"Тайлер Лэтэм выступал за Cloud9 и вместе с командой выиграл ELEAGUE Major Boston 2018, первый Major североамериканского состава. В 2015 году вошёл в топ-20 HLTV. В ESPORTS CAREER SIMULATOR он возвращается как спокойный снайпер, которому особенно помогают позиционная игра и выдержка в решающих раундах.","en":"Tyler Latham won ELEAGUE Major Boston 2018 with Cloud9, the first Major title for a North American lineup. He appeared in HLTV's 2015 top 20. In ESPORTS CAREER SIMULATOR he returns as a patient AWPer whose positional play and composure matter in decisive rounds."},
	{"name":"autimatic","role":"RIFLER","base":80.8,"seed_elo":3450,"age":29,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/Autimatic","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[82,79,83,77,83,82,83,77,78,84],"caps":[85,82,86,80,86,86,87,81,82,88],"maps":[85,83,81,82,79],"consistency":85,"potential":83.8,"style":"Гибкий рифлер"},"ru":"Тимоти Та выиграл ELEAGUE Major Boston 2018 в составе Cloud9. Позднее пробовал себя в VALORANT и в 2022 году вернулся в профессиональный CS:GO с Evil Geniuses. В ESPORTS CAREER SIMULATOR он ещё способен конкурировать за профессиональный контракт, используя гибкость между винтовками и снайперской ролью.","en":"Timothy Ta won ELEAGUE Major Boston 2018 with Cloud9. He later competed in VALORANT before returning to professional CS:GO with Evil Geniuses in 2022. In ESPORTS CAREER SIMULATOR he can still compete for a professional contract through adaptable rifle and secondary AWP play."},
	{"name":"shroud","role":"RIFLER","base":78.2,"seed_elo":3100,"age":31,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/Shroud","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[85,83,83,79,85,72,77,65,72,81],"caps":[88,86,86,82,88,76,81,69,76,85],"maps":[85,76,72,77,74],"consistency":76,"potential":81.2,"style":"Механика и стриминг"},"ru":"Майкл Гжесик приобрёл известность как игрок Cloud9, затем завершил профессиональную карьеру в CS:GO и стал одним из узнаваемых стримеров. В ESPORTS CAREER SIMULATOR он представлен альтернативным игровым образом: медийный рифлер с сильной механикой, но меньшей ориентацией на командную тактику и плотный турнирный календарь.","en":"Michael Grzesiek became known as a Cloud9 player before retiring from professional CS:GO and building a prominent streaming career. In ESPORTS CAREER SIMULATOR he is an alternative simulated media player, with strong mechanics but less emphasis on structured team tactics and a packed tournament calendar."},
	{"name":"AdreN","role":"RIFLER","base":79,"seed_elo":3100,"age":35,"category":"VETERAN","talent":"ORDINARY","rank":0,"role_known":true,"source":"https://liquipedia.net/counterstrike/AdreN_%28Kazakh_player%29","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[76,68,80,72,80,85,84,80,82,83],"caps":[79,71,83,75,83,89,88,84,86,87],"maps":[84,83,78,82,77],"consistency":85,"potential":82,"style":"Опыт и клатчи"},"ru":"Даурен Кыстаубаев прошёл путь от Counter-Strike 1.6 до Virtus.pro, HellRaisers и Gambit. Вместе с Gambit выиграл PGL Major Kraków 2017 и получил MVP турнира. В ESPORTS CAREER SIMULATOR его игровая карьера строится вокруг опыта, грамотных разменов и решений в поздних раундах.","en":"Dauren Kystaubayev progressed from Counter-Strike 1.6 through Virtus.pro, HellRaisers and Gambit. With Gambit he won PGL Major Kraków 2017 and received the tournament MVP. His simulated career in ESPORTS CAREER SIMULATOR emphasizes experience, trading and late-round decisions."},
	{"name":"bratishkinoff","role":"SUPPORT","base":48.6,"seed_elo":1750,"age":27,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.cybersport.ru/tags/cs2/bratishkinoff-i-bk-pari-anonsirovali-turnir-po-cs2-s-uchastiem-recrent-evelone-i-drugikh-strimerov","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[43,42,45,47,45,53,51,55,61,44],"caps":[50,49,53,54,52,61,59,63,69,51],"maps":[57,53,50,48,50],"consistency":48,"potential":56.1,"style":"Медийные миксы"},"ru":"Владимир Семенюк известен развлекательными трансляциями и организацией медийных турниров, включая турнир CS2 в формате 2×2 в 2023 году. В ESPORTS CAREER SIMULATOR его симулированный персонаж предпочитает дружеские миксы, помогает команде информацией и развивает стрельбу без претензии на профессиональный уровень.","en":"Vladimir Semenyuk is known for variety streams and creator events, including a CS2 two-versus-two tournament announced in 2023. In ESPORTS CAREER SIMULATOR his simulated career focuses on friendly stacks, useful calls and improving his mechanics rather than immediate professional success."},
	{"name":"fANDER","role":"ENTRY","base":74.8,"seed_elo":3350,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://twitchtracker.com/fandercs/streams","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[79,82,76,80,81,69,72,65,68,76],"caps":[83,86,81,84,85,74,77,70,73,80],"maps":[82,77,73,71,75],"consistency":78,"potential":79.3,"style":"Агрессивные первые контакты"},"ru":"Илья Багреев ведёт трансляции Counter-Strike под ником fANDERCS и участвует в шоу-матчах. В ESPORTS CAREER SIMULATOR его игровой образ — быстрый энтри, который ищет первые контакты, предпочитает интенсивную практику и способен стать ценным партнёром в рейтинговом стаке.","en":"Ilya Bagrev broadcasts Counter-Strike as fANDERCS and participates in showmatches. In ESPORTS CAREER SIMULATOR his simulated profile is a fast entry player who looks for opening engagements, practices actively and can become a valuable ranked teammate."},
	{"name":"Jerry","role":"IGL","base":78.7,"seed_elo":3450,"age":27,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://liquipedia.net/counterstrike/Jerry","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[72,69,73,69,76,88,84,86,91,79],"caps":[76,73,78,73,80,93,89,91,96,83],"maps":[82,86,81,85,80],"consistency":84,"potential":83.2,"style":"Тактический капитан"},"ru":"Андрей Мехряков выступал за FORZE с 2017 по 2023 год, после чего продолжил карьеру в PARIVISION. В ESPORTS CAREER SIMULATOR его альтернативная медийная карьера опирается на капитанский опыт, работу с гранатами и координацию разменов. Механические навыки не превращают его в универсальную звезду.","en":"Andrey Mekhryakov played for FORZE from 2017 to 2023 before continuing his career with PARIVISION. His alternative media career in ESPORTS CAREER SIMULATOR emphasizes leadership, utility and coordinated trades rather than making him an all-purpose mechanical superstar."},
	{"name":"WorldEdit","role":"AWP","base":77.1,"seed_elo":3100,"age":34,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://liquipedia.net/counterstrike/WorldEdit","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[79,74,65,70,83,83,86,74,76,81],"caps":[82,77,68,73,86,86,89,77,79,84],"maps":[83,79,72,85,73],"consistency":81,"potential":80.1,"style":"Позиционная игра с AWP"},"ru":"Георгий Яскин — игрок Counter-Strike, выступавший ещё в эпоху Source и CS:GO. В ESPORTS CAREER SIMULATOR его альтернативный медийный образ сохраняет опыт снайпера: грамотные углы, выбор момента для выстрела и спокойная игра в поздних раундах, при более скромном запасе механического роста.","en":"Georgiy Yaskin competed in Counter-Strike across the Source and CS:GO eras. His alternative media profile in ESPORTS CAREER SIMULATOR retains experienced AWP positioning, deliberate timing and late-round composure, with a more limited reserve of mechanical growth."},
	{"name":"NS","role":"SUPPORT","base":46.3,"seed_elo":1550,"age":37,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://esports.ru/counter-strike-2/news/ns-budet-kommentirovat-finalnye-matchi-iem-katowice-2025/","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[37,34,40,39,42,61,54,49,65,42],"caps":[40,37,43,42,45,64,57,52,68,45],"maps":[48,46,43,45,44],"consistency":51,"potential":49.3,"style":"Информация и поддержка"},"ru":"Ярослав Кузнецов известен прежде всего по Dota 2, а в 2025 году объявил о планах комментировать финальные матчи IEM Katowice по CS2. В ESPORTS CAREER SIMULATOR его альтернативная карьера — медийный саппорт, который переносит командное мышление в новую дисциплину и постепенно осваивает механику шутера.","en":"Yaroslav Kuznetsov is primarily known for Dota 2 and announced plans to commentate the closing matches of IEM Katowice 2025 in CS2. His alternative career in ESPORTS CAREER SIMULATOR is a media support player learning shooter mechanics while bringing a team-oriented approach."},
	{"name":"summit1g","role":"RIFLER","base":67.9,"seed_elo":2350,"age":38,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://tradeit.gg/csgo/player/summit1g","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[66,61,69,64,69,73,74,63,69,71],"caps":[69,64,72,67,72,76,77,66,72,74],"maps":[74,71,63,68,65],"consistency":69,"potential":70.9,"style":"Опыт и чтение соперника"},"ru":"Джарид Лазар стал известен под ником summit1g благодаря трансляциям игр, в том числе Counter-Strike. В ESPORTS CAREER SIMULATOR его игровая версия сочетает многолетний опыт шутеров с медийной карьерой: предпочитает свободный стиль, читает соперника и не обязан возвращаться на профессиональную сцену.","en":"Jaryd Lazar became known as summit1g through gaming streams, including Counter-Strike. In ESPORTS CAREER SIMULATOR his simulated profile combines years of shooter experience with a media career, favors flexible play and reading opponents, and is not required to return to the professional circuit."},
	{"name":"launders","role":"SUPPORT","base":72.6,"seed_elo":2600,"age":35,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://csdb.gg/creators/","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[63,59,64,61,70,85,82,83,86,73],"caps":[66,62,67,64,73,88,85,86,89,76],"maps":[80,82,78,79,73],"consistency":77,"potential":75.6,"style":"Анализ раундов и гранаты"},"ru":"Mohan Govindasamy известен как комментатор Counter-Strike и автор аналитических разборов. В ESPORTS CAREER SIMULATOR его симулированная карьера строится вокруг позиционной дисциплины, поддержки партнёров и применения знаний о раундах на практике, а не вокруг рекордной скорости реакции.","en":"Mohan Govindasamy is known for Counter-Strike commentary and analytical content. His simulated career in ESPORTS CAREER SIMULATOR emphasizes positional discipline, teammate support and applying round analysis in matches rather than exceptional reaction speed."},
	{"name":"WarOwl","role":"SUPPORT","base":67.1,"seed_elo":2100,"age":35,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://csdb.gg/creators/","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[57,55,61,59,67,77,75,79,75,66],"caps":[60,58,64,62,70,80,78,82,78,69],"maps":[75,74,67,71,66],"consistency":74,"potential":70.1,"style":"Фундаментальная игра"},"ru":"WarOwl создаёт обучающий контент по Counter-Strike с упором на базовые принципы игры. В ESPORTS CAREER SIMULATOR его игровой образ выбирает аккуратное позиционирование, полезные гранаты и понятную коммуникацию; такой игрок может усилить организованную пятёрку, не будучи элитным дуэлянтом.","en":"WarOwl creates educational Counter-Strike content focused on fundamentals. His simulated profile in ESPORTS CAREER SIMULATOR favors careful positioning, helpful utility and clear communication, contributing to an organized five without being an elite duelist."},
	{"name":"m0E","role":"AWP","base":68.7,"seed_elo":2450,"age":39,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://liquipedia.net/counterstrike/M0E","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[70,65,59,62,76,74,79,64,65,73],"caps":[73,68,62,65,79,77,82,67,68,76],"maps":[77,71,64,76,65],"consistency":67,"potential":71.7,"style":"Снайпер старой школы"},"ru":"Mohamad Assad выступал в Counter-Strike: Source и CS:GO, затем сосредоточился на стриминге. В ESPORTS CAREER SIMULATOR его альтернативная игровая версия — опытный снайпер, которому помогают знание типичных позиций и тайминги. Возраст ограничивает потенциал дальнейшего роста реакции.","en":"Mohamad Assad competed in Counter-Strike: Source and CS:GO before focusing on streaming. In ESPORTS CAREER SIMULATOR his alternative profile is an experienced AWPer who relies on familiar positions and timing, with age limiting the potential for further reaction-speed gains."},
	{"name":"FURIOUSSS","role":"ENTRY","base":74.1,"seed_elo":2950,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.youtube.com/watch?v=QxqtRrw2hY4","source_elo":0,"reference_status":"ESTIMATE","legend_stats":{"start":[80,80,77,82,83,67,69,63,66,74],"caps":[84,84,82,86,87,72,74,68,71,78],"maps":[82,77,74,71,75],"consistency":76,"potential":78.6,"style":"Механика и активные дуэли"},"ru":"FURIOUSSS выпускает ролики по Counter-Strike, в том числе испытания в матчах FACEIT, и ведёт трансляции под ником furi. В ESPORTS CAREER SIMULATOR его игровой образ делает ставку на быстрые дуэли, движение и точность прицела; развитие командной дисциплины остаётся отдельной задачей.","en":"FURIOUSSS publishes Counter-Strike videos including FACEIT match challenges and streams as furi. In ESPORTS CAREER SIMULATOR his simulated profile favors quick duels, movement and crosshair precision, with structured teamwork remaining an area for development."},
	{"name":"Cristiano Ronaldo","role":"RIFLER","base":34,"seed_elo":650,"age":40,"category":"ATHLETE","talent":"TALENT","rank":0,"role_known":false,"source":"https://www.fifa.com/en/tournaments/mens/worldcup/articles/cristiano-ronaldo-portugal-retirement-career-tribute","source_elo":0,"reference_status":"ESTIMATE","ru":"Криштиану Роналду — португальский футболист. В альтернативной вселенной ESPORTS CAREER SIMULATOR он пробует Counter-Strike как любитель вне футбола. Его игровой ник, роль, навыки, рейтинг и история матчей вымышлены и формируются симуляцией: подтверждённого личного FACEIT-профиля не найдено.","en":"Cristiano Ronaldo is a Portuguese footballer. In the alternate universe of ESPORTS CAREER SIMULATOR he tries Counter-Strike as a recreational player away from football. His game nickname, role, skill, Elo and match history are fictional and simulated; no verified personal FACEIT account was found."},
	{"name":"Lionel Messi","role":"RIFLER","base":34,"seed_elo":650,"age":38,"category":"ATHLETE","talent":"TALENT","rank":0,"role_known":false,"source":"https://www.dust2.us/news/41276/lionel-messi-invests-in-esports-org-plans-to-enter-cs2","source_elo":0,"reference_status":"ESTIMATE","ru":"Лионель Месси — аргентинский футболист, ставший партнёром KRÜ Esports в 2023 году. В ESPORTS CAREER SIMULATOR он также появляется как вымышленный любитель Counter-Strike. Владение клубом не подтверждает личный опыт игры; его роль, навыки, рейтинг и результаты матчей моделируются.","en":"Lionel Messi is an Argentine footballer who became a partner in KRÜ Esports in 2023. In ESPORTS CAREER SIMULATOR he also appears as a fictional recreational Counter-Strike player. Esports ownership does not establish personal playing experience; his role, skill, Elo and match results are simulated."},
	{"name":"Neymar Jr","role":"RIFLER","base":39,"seed_elo":767,"age":33,"category":"ATHLETE","talent":"TALENT","rank":0,"role_known":false,"source":"https://www.dust2.in/news/59434/how-good-are-sports-celebrities-at-counter-strike","source_elo":767,"reference_status":"PUBLIC_ELO","ru":"Неймар — бразильский футболист, публично игравший в Counter-Strike. В марте 2025 года СМИ указывали 767 ELO его FACEIT-аккаунта. В ESPORTS CAREER SIMULATOR расписание, навыки и результаты матчей моделируются, а спорт остаётся основной профессией.","en":"Neymar is a Brazilian footballer publicly known to play Counter-Strike. In March 2025 media reported 767 FACEIT Elo. ESPORTS CAREER SIMULATOR simulates his schedule, skills and match results, with football remaining his primary occupation."},
	{"name":"LeBron James","role":"SUPPORT","base":34,"seed_elo":650,"age":41,"category":"ATHLETE","talent":"TALENT","rank":0,"role_known":false,"source":"https://www.nba.com/player/2544/lebron-james/bio","source_elo":0,"reference_status":"ESTIMATE","ru":"Леброн Джеймс — американский баскетболист. В альтернативной версии ESPORTS CAREER SIMULATOR он изредка играет в Counter-Strike после спортивных тренировок. Его аккаунт FACEIT, рейтинг, навыки и распорядок дня вымышлены; подтверждённой личной статистики FACEIT нет.","en":"LeBron James is an American basketball player. In the alternate world of ESPORTS CAREER SIMULATOR he occasionally plays Counter-Strike after sports practice. His FACEIT account, Elo, skills and schedule are fictional; no verified personal FACEIT statistics are claimed."},
	# Population expansion: IDs npc_900155 through npc_900299, ordinary ladder entrants.
	{"name":"TundraDash","role":"ENTRY","base":19.1,"seed_elo":410,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"TundraDash — вымышленный игрок FACEIT: учится на инженера и играет после пар. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"TundraDash is a fictional FACEIT player who studies engineering and queues after classes. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"FernPace","role":"SUPPORT","base":22.8,"seed_elo":430,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"FernPace — вымышленный игрок FACEIT: работает в сфере обслуживания и ценит свободные выходные. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"FernPace is a fictional FACEIT player who works in service and values free weekends. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"LynxWick","role":"IGL","base":23.5,"seed_elo":455,"age":35,"category":"FACEIT","talent":"ORDINARY","ru":"LynxWick — вымышленный игрок FACEIT: посещает вечерние курсы и катает по выходным. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"LynxWick is a fictional FACEIT player who attends evening classes and queues on weekends. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"HazeLatch","role":"ENTRY","base":24.1,"seed_elo":475,"age":38,"category":"FACEIT","talent":"ORDINARY","ru":"HazeLatch — вымышленный игрок FACEIT: работает в логистике со сменным графиком. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"HazeLatch is a fictional FACEIT player who works rotating shifts in logistics. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"DuneThread","role":"AWP","base":24.6,"seed_elo":495,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"DuneThread — вымышленный игрок FACEIT: интересуется радиотехникой и собирает игровые компьютеры. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"DuneThread is a fictional FACEIT player who enjoys radio electronics and builds gaming PCs. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"BorealFrame","role":"RIFLER","base":25.1,"seed_elo":515,"age":33,"category":"FACEIT","talent":"ORDINARY","ru":"BorealFrame — вымышленный игрок FACEIT: занимается репетиторством и тренируется в свободные окна. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"BorealFrame is a fictional FACEIT player who tutors students and practices in free windows. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"CinderRift","role":"ENTRY","base":25.6,"seed_elo":535,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"CinderRift — вымышленный игрок FACEIT: занимается ремонтом электроники и играет с друзьями. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"CinderRift is a fictional FACEIT player who repairs electronics and plays with friends. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"RavenStep","role":"IGL","base":26.3,"seed_elo":560,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"RavenStep — вымышленный игрок FACEIT: проводит свободное время в локальном компьютерном клубе. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"RavenStep is a fictional FACEIT player who spends spare time in a local computer club. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"SaffronBeam","role":"SUPPORT","base":30,"seed_elo":580,"age":40,"category":"FACEIT","talent":"ORDINARY","ru":"SaffronBeam — вымышленный игрок FACEIT: работает в мастерской и выбирает короткие вечерние сессии. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"SaffronBeam is a fictional FACEIT player who works in a workshop and prefers short evening sessions. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"SeaglassFlick","role":"AWP","base":30.5,"seed_elo":600,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"SeaglassFlick — вымышленный игрок FACEIT: совмещает удаленную работу и вечерние тренировки. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"SeaglassFlick is a fictional FACEIT player who combines remote work with evening practice. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"BramblePry","role":"RIFLER","base":31,"seed_elo":620,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"BramblePry — вымышленный игрок FACEIT: учится в университете и пробует собирать постоянный стак. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"BramblePry is a fictional FACEIT player who attends university and tries to build a regular stack. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"ClayWire","role":"SUPPORT","base":31.5,"seed_elo":640,"age":25,"category":"FACEIT","talent":"TALENT","ru":"ClayWire — вымышленный игрок FACEIT: учится на дизайнера и тренируется между проектами. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"ClayWire is a fictional FACEIT player who studies design and practices between projects. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"MartenRelay","role":"IGL","base":31.9,"seed_elo":665,"age":37,"category":"FACEIT","talent":"ORDINARY","ru":"MartenRelay — вымышленный игрок FACEIT: вернулся в CS после перерыва и не спешит с рейтингом. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"MartenRelay is a fictional FACEIT player who returned to CS after a break and is in no rush to climb. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"VioletArc","role":"RIFLER","base":31.9,"seed_elo":685,"age":37,"category":"FACEIT","talent":"ORDINARY","ru":"VioletArc — вымышленный игрок FACEIT: после работы играет в небольшом дружеском сообществе. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"VioletArc is a fictional FACEIT player who plays after work in a small group of friends. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"ReedGauge","role":"AWP","base":31.9,"seed_elo":705,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"ReedGauge — вымышленный игрок FACEIT: работает в офисе и планирует игровые сессии заранее. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"ReedGauge is a fictional FACEIT player who works in an office and plans gaming sessions in advance. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"HeronGlide","role":"ENTRY","base":35.1,"seed_elo":725,"age":28,"category":"FACEIT","talent":"ORDINARY","ru":"HeronGlide — вымышленный игрок FACEIT: работает в магазине техники и тренируется после смены. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"HeronGlide is a fictional FACEIT player who works in a tech store and practices after shifts. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"AlderTempo","role":"SUPPORT","base":35.1,"seed_elo":745,"age":26,"category":"FACEIT","talent":"PROMISING","ru":"AlderTempo — вымышленный игрок FACEIT: учится программированию и часто разбирает свои демки. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"AlderTempo is a fictional FACEIT player who studies programming and frequently reviews demos. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"MicaTakt","role":"IGL","base":35.2,"seed_elo":770,"age":31,"category":"FACEIT","talent":"ORDINARY","ru":"MicaTakt — вымышленный игрок FACEIT: работает в типографии и иногда играет до начала смены. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"MicaTakt is a fictional FACEIT player who works at a print shop and sometimes queues before a shift. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"KiteVane","role":"ENTRY","base":35.2,"seed_elo":790,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"KiteVane — вымышленный игрок FACEIT: работает техником и любит анализировать причины ошибок. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"KiteVane is a fictional FACEIT player who works as a technician and likes analyzing mistakes. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"CrescentKnot","role":"AWP","base":35.1,"seed_elo":805,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"CrescentKnot — вымышленный игрок FACEIT: совмещает учебу с любительскими соревнованиями. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"CrescentKnot is a fictional FACEIT player who combines studies with amateur competitions. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"IrisChalk","role":"RIFLER","base":35,"seed_elo":820,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"IrisChalk — вымышленный игрок FACEIT: работает в строительной бригаде и играет в дни отдыха. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"IrisChalk is a fictional FACEIT player who works on a construction crew and plays on days off. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"MapleScope","role":"ENTRY","base":34.8,"seed_elo":830,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"MapleScope — вымышленный игрок FACEIT: учится на инженера и играет после пар. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"MapleScope is a fictional FACEIT player who studies engineering and queues after classes. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"FallowSway","role":"IGL","base":37.8,"seed_elo":845,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"FallowSway — вымышленный игрок FACEIT: работает в сфере обслуживания и ценит свободные выходные. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"FallowSway is a fictional FACEIT player who works in service and values free weekends. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"FlintDrift","role":"SUPPORT","base":37.7,"seed_elo":860,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"FlintDrift — вымышленный игрок FACEIT: посещает вечерние курсы и катает по выходным. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"FlintDrift is a fictional FACEIT player who attends evening classes and queues on weekends. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"MarblePulse","role":"AWP","base":37.5,"seed_elo":870,"age":39,"category":"FACEIT","talent":"ORDINARY","ru":"MarblePulse — вымышленный игрок FACEIT: работает в логистике со сменным графиком. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"MarblePulse is a fictional FACEIT player who works rotating shifts in logistics. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"RookSkein","role":"RIFLER","base":37.4,"seed_elo":885,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"RookSkein — вымышленный игрок FACEIT: интересуется радиотехникой и собирает игровые компьютеры. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"RookSkein is a fictional FACEIT player who enjoys radio electronics and builds gaming PCs. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"EmberRidge","role":"SUPPORT","base":37.2,"seed_elo":895,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"EmberRidge — вымышленный игрок FACEIT: занимается репетиторством и тренируется в свободные окна. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"EmberRidge is a fictional FACEIT player who tutors students and practices in free windows. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"AshenHold","role":"IGL","base":37,"seed_elo":910,"age":28,"category":"FACEIT","talent":"PROMISING","ru":"AshenHold — вымышленный игрок FACEIT: занимается ремонтом электроники и играет с друзьями. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"AshenHold is a fictional FACEIT player who repairs electronics and plays with friends. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"PloverShift","role":"RIFLER","base":36.8,"seed_elo":920,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"PloverShift — вымышленный игрок FACEIT: проводит свободное время в локальном компьютерном клубе. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"PloverShift is a fictional FACEIT player who spends spare time in a local computer club. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"BirchLoop","role":"IGL","base":39.9,"seed_elo":935,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"BirchLoop — вымышленный игрок FACEIT: работает в мастерской и выбирает короткие вечерние сессии. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"BirchLoop is a fictional FACEIT player who works in a workshop and prefers short evening sessions. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"PineTrace","role":"RIFLER","base":39.8,"seed_elo":950,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"PineTrace — вымышленный игрок FACEIT: учится на медика и не всегда может выделить целый вечер. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"PineTrace is a fictional FACEIT player who studies medicine and cannot always spare a full evening. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"SparrowHush","role":"AWP","base":39.5,"seed_elo":960,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"SparrowHush — вымышленный игрок FACEIT: работает в библиотеке и предпочитает спокойную командную игру. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"SparrowHush is a fictional FACEIT player who works in a library and prefers calm team play. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"WillowTide","role":"ENTRY","base":39.4,"seed_elo":975,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"WillowTide — вымышленный игрок FACEIT: работает на кухне и чаще играет поздним вечером. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"WillowTide is a fictional FACEIT player who works in a kitchen and usually plays late evenings. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"HollowCrate","role":"SUPPORT","base":39.2,"seed_elo":985,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"HollowCrate — вымышленный игрок FACEIT: учится на экономиста и ведет записи о своих матчах. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"HollowCrate is a fictional FACEIT player who studies economics and keeps notes on matches. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"LarchRim","role":"IGL","base":39.1,"seed_elo":1000,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"LarchRim — вымышленный игрок FACEIT: учится на архитектора и чередует игру с долгими проектами. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"LarchRim is a fictional FACEIT player who studies architecture and alternates play with long projects. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"OspreyMote","role":"ENTRY","base":38.9,"seed_elo":1010,"age":18,"category":"FACEIT","talent":"ORDINARY","ru":"OspreyMote — вымышленный игрок FACEIT: учится в колледже и любит короткие механические тренировки. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"OspreyMote is a fictional FACEIT player who attends college and likes short mechanical practice sessions. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"CedarGrit","role":"AWP","base":41.9,"seed_elo":1025,"age":31,"category":"FACEIT","talent":"ORDINARY","ru":"CedarGrit — вымышленный игрок FACEIT: работает в магазине техники и тренируется после смены. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"CedarGrit is a fictional FACEIT player who works in a tech store and practices after shifts. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"SlateTurn","role":"RIFLER","base":41.7,"seed_elo":1040,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"SlateTurn — вымышленный игрок FACEIT: учится программированию и часто разбирает свои демки. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"SlateTurn is a fictional FACEIT player who studies programming and frequently reviews demos. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"AspenMark","role":"ENTRY","base":41.5,"seed_elo":1050,"age":24,"category":"FACEIT","talent":"PROMISING","ru":"AspenMark — вымышленный игрок FACEIT: работает в типографии и иногда играет до начала смены. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"AspenMark is a fictional FACEIT player who works at a print shop and sometimes queues before a shift. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"QuartzSwivel","role":"IGL","base":41.3,"seed_elo":1065,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"QuartzSwivel — вымышленный игрок FACEIT: работает техником и любит анализировать причины ошибок. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"QuartzSwivel is a fictional FACEIT player who works as a technician and likes analyzing mistakes. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"DuskTap","role":"SUPPORT","base":41.1,"seed_elo":1075,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"DuskTap — вымышленный игрок FACEIT: совмещает учебу с любительскими соревнованиями. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"DuskTap is a fictional FACEIT player who combines studies with amateur competitions. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"CairnDash","role":"AWP","base":40.9,"seed_elo":1090,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"CairnDash — вымышленный игрок FACEIT: работает в строительной бригаде и играет в дни отдыха. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"CairnDash is a fictional FACEIT player who works on a construction crew and plays on days off. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"CopperPace","role":"RIFLER","base":40.7,"seed_elo":1100,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"CopperPace — вымышленный игрок FACEIT: учится на инженера и играет после пар. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"CopperPace is a fictional FACEIT player who studies engineering and queues after classes. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"SiltWick","role":"SUPPORT","base":43.7,"seed_elo":1115,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"SiltWick — вымышленный игрок FACEIT: работает в сфере обслуживания и ценит свободные выходные. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"SiltWick is a fictional FACEIT player who works in service and values free weekends. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"OtterLatch","role":"IGL","base":43.5,"seed_elo":1130,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"OtterLatch — вымышленный игрок FACEIT: посещает вечерние курсы и катает по выходным. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"OtterLatch is a fictional FACEIT player who attends evening classes and queues on weekends. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"FrostThread","role":"RIFLER","base":43.3,"seed_elo":1140,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"FrostThread — вымышленный игрок FACEIT: учится на дизайнера и тренируется между проектами. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"FrostThread is a fictional FACEIT player who studies design and practices between projects. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"WheatFrame","role":"AWP","base":43.1,"seed_elo":1155,"age":37,"category":"FACEIT","talent":"ORDINARY","ru":"WheatFrame — вымышленный игрок FACEIT: вернулся в CS после перерыва и не спешит с рейтингом. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"WheatFrame is a fictional FACEIT player who returned to CS after a break and is in no rush to climb. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"ThistleRift","role":"ENTRY","base":42.8,"seed_elo":1165,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"ThistleRift — вымышленный игрок FACEIT: после работы играет в небольшом дружеском сообществе. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"ThistleRift is a fictional FACEIT player who plays after work in a small group of friends. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"SableStep","role":"SUPPORT","base":42.7,"seed_elo":1180,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"SableStep — вымышленный игрок FACEIT: работает в офисе и планирует игровые сессии заранее. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"SableStep is a fictional FACEIT player who works in an office and plans gaming sessions in advance. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"MossBeam","role":"IGL","base":42.6,"seed_elo":1195,"age":21,"category":"FACEIT","talent":"PROMISING","ru":"MossBeam — вымышленный игрок FACEIT: занимается фото и видеомонтажом на заказ. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"MossBeam is a fictional FACEIT player who works freelance in photography and video editing. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"CobaltFlick","role":"ENTRY","base":45.5,"seed_elo":1205,"age":28,"category":"FACEIT","talent":"ORDINARY","ru":"CobaltFlick — вымышленный игрок FACEIT: подрабатывает курьером и играет в свободные часы. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"CobaltFlick is a fictional FACEIT player who works part-time as a courier and plays in free hours. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"JuniperPry","role":"AWP","base":45.3,"seed_elo":1220,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"JuniperPry — вымышленный игрок FACEIT: учится на медика и не всегда может выделить целый вечер. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"JuniperPry is a fictional FACEIT player who studies medicine and cannot always spare a full evening. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"SatinWire","role":"RIFLER","base":45.2,"seed_elo":1235,"age":41,"category":"FACEIT","talent":"ORDINARY","ru":"SatinWire — вымышленный игрок FACEIT: работает в библиотеке и предпочитает спокойную командную игру. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"SatinWire is a fictional FACEIT player who works in a library and prefers calm team play. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"FjordRelay","role":"ENTRY","base":44.9,"seed_elo":1245,"age":28,"category":"FACEIT","talent":"ORDINARY","ru":"FjordRelay — вымышленный игрок FACEIT: работает на кухне и чаще играет поздним вечером. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"FjordRelay is a fictional FACEIT player who works in a kitchen and usually plays late evenings. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"WrenArc","role":"IGL","base":44.8,"seed_elo":1260,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"WrenArc — вымышленный игрок FACEIT: учится на экономиста и ведет записи о своих матчах. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"WrenArc is a fictional FACEIT player who studies economics and keeps notes on matches. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"TundraPry","role":"SUPPORT","base":44.6,"seed_elo":1275,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"TundraPry — вымышленный игрок FACEIT: учится на архитектора и чередует игру с долгими проектами. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"TundraPry is a fictional FACEIT player who studies architecture and alternates play with long projects. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"FernWire","role":"AWP","base":44.4,"seed_elo":1285,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"FernWire — вымышленный игрок FACEIT: учится в колледже и любит короткие механические тренировки. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"FernWire is a fictional FACEIT player who attends college and likes short mechanical practice sessions. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"LynxRelay","role":"RIFLER","base":47.4,"seed_elo":1300,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"LynxRelay — вымышленный игрок FACEIT: работает в магазине техники и тренируется после смены. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"LynxRelay is a fictional FACEIT player who works in a tech store and practices after shifts. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"HazeArc","role":"AWP","base":47.2,"seed_elo":1315,"age":23,"category":"FACEIT","talent":"TALENT","ru":"HazeArc — вымышленный игрок FACEIT: учится программированию и часто разбирает свои демки. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"HazeArc is a fictional FACEIT player who studies programming and frequently reviews demos. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"DuneGauge","role":"RIFLER","base":47,"seed_elo":1325,"age":37,"category":"FACEIT","talent":"ORDINARY","ru":"DuneGauge — вымышленный игрок FACEIT: работает в типографии и иногда играет до начала смены. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"DuneGauge is a fictional FACEIT player who works at a print shop and sometimes queues before a shift. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"BorealGlide","role":"SUPPORT","base":46.8,"seed_elo":1340,"age":28,"category":"FACEIT","talent":"PROMISING","ru":"BorealGlide — вымышленный игрок FACEIT: занимается репетиторством и тренируется в свободные окна. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"BorealGlide is a fictional FACEIT player who tutors students and practices in free windows. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"CinderTempo","role":"IGL","base":46.7,"seed_elo":1355,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"CinderTempo — вымышленный игрок FACEIT: занимается ремонтом электроники и играет с друзьями. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"CinderTempo is a fictional FACEIT player who repairs electronics and plays with friends. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"RavenTakt","role":"RIFLER","base":46.4,"seed_elo":1365,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"RavenTakt — вымышленный игрок FACEIT: проводит свободное время в локальном компьютерном клубе. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"RavenTakt is a fictional FACEIT player who spends spare time in a local computer club. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"SaffronVane","role":"AWP","base":46.3,"seed_elo":1380,"age":35,"category":"FACEIT","talent":"ORDINARY","ru":"SaffronVane — вымышленный игрок FACEIT: работает в мастерской и выбирает короткие вечерние сессии. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"SaffronVane is a fictional FACEIT player who works in a workshop and prefers short evening sessions. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"SeaglassKnot","role":"ENTRY","base":49.3,"seed_elo":1395,"age":37,"category":"FACEIT","talent":"ORDINARY","ru":"SeaglassKnot — вымышленный игрок FACEIT: совмещает удаленную работу и вечерние тренировки. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"SeaglassKnot is a fictional FACEIT player who combines remote work with evening practice. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"BrambleChalk","role":"SUPPORT","base":49,"seed_elo":1405,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"BrambleChalk — вымышленный игрок FACEIT: учится в университете и пробует собирать постоянный стак. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"BrambleChalk is a fictional FACEIT player who attends university and tries to build a regular stack. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"ClayScope","role":"IGL","base":48.9,"seed_elo":1420,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"ClayScope — вымышленный игрок FACEIT: учится на дизайнера и тренируется между проектами. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"ClayScope is a fictional FACEIT player who studies design and practices between projects. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"MartenSway","role":"ENTRY","base":48.7,"seed_elo":1435,"age":38,"category":"FACEIT","talent":"ORDINARY","ru":"MartenSway — вымышленный игрок FACEIT: вернулся в CS после перерыва и не спешит с рейтингом. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"MartenSway is a fictional FACEIT player who returned to CS after a break and is in no rush to climb. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"VioletDrift","role":"AWP","base":48.4,"seed_elo":1445,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"VioletDrift — вымышленный игрок FACEIT: после работы играет в небольшом дружеском сообществе. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"VioletDrift is a fictional FACEIT player who plays after work in a small group of friends. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"ReedPulse","role":"RIFLER","base":48.3,"seed_elo":1460,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"ReedPulse — вымышленный игрок FACEIT: работает в офисе и планирует игровые сессии заранее. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"ReedPulse is a fictional FACEIT player who works in an office and plans gaming sessions in advance. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"HeronSkein","role":"ENTRY","base":48.2,"seed_elo":1475,"age":28,"category":"FACEIT","talent":"ORDINARY","ru":"HeronSkein — вымышленный игрок FACEIT: занимается фото и видеомонтажом на заказ. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"HeronSkein is a fictional FACEIT player who works freelance in photography and video editing. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"AlderRidge","role":"IGL","base":51.1,"seed_elo":1485,"age":25,"category":"FACEIT","talent":"PROMISING","ru":"AlderRidge — вымышленный игрок FACEIT: подрабатывает курьером и играет в свободные часы. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"AlderRidge is a fictional FACEIT player who works part-time as a courier and plays in free hours. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"MicaHold","role":"SUPPORT","base":50.9,"seed_elo":1500,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"MicaHold — вымышленный игрок FACEIT: учится на медика и не всегда может выделить целый вечер. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"MicaHold is a fictional FACEIT player who studies medicine and cannot always spare a full evening. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"KiteShift","role":"AWP","base":50.7,"seed_elo":1515,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"KiteShift — вымышленный игрок FACEIT: работает в библиотеке и предпочитает спокойную командную игру. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"KiteShift is a fictional FACEIT player who works in a library and prefers calm team play. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"CrescentLoop","role":"RIFLER","base":50.5,"seed_elo":1525,"age":31,"category":"FACEIT","talent":"ORDINARY","ru":"CrescentLoop — вымышленный игрок FACEIT: работает на кухне и чаще играет поздним вечером. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"CrescentLoop is a fictional FACEIT player who works in a kitchen and usually plays late evenings. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"IrisTrace","role":"SUPPORT","base":50.3,"seed_elo":1540,"age":37,"category":"FACEIT","talent":"ORDINARY","ru":"IrisTrace — вымышленный игрок FACEIT: работает в строительной бригаде и играет в дни отдыха. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"IrisTrace is a fictional FACEIT player who works on a construction crew and plays on days off. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"MapleHush","role":"IGL","base":50,"seed_elo":1550,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"MapleHush — вымышленный игрок FACEIT: учится на инженера и играет после пар. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"MapleHush is a fictional FACEIT player who studies engineering and queues after classes. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"FallowTide","role":"RIFLER","base":49.8,"seed_elo":1565,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"FallowTide — вымышленный игрок FACEIT: работает в сфере обслуживания и ценит свободные выходные. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"FallowTide is a fictional FACEIT player who works in service and values free weekends. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"FlintCrate","role":"AWP","base":52.8,"seed_elo":1580,"age":33,"category":"FACEIT","talent":"ORDINARY","ru":"FlintCrate — вымышленный игрок FACEIT: посещает вечерние курсы и катает по выходным. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"FlintCrate is a fictional FACEIT player who attends evening classes and queues on weekends. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"MarbleRim","role":"ENTRY","base":52.5,"seed_elo":1590,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"MarbleRim — вымышленный игрок FACEIT: работает в логистике со сменным графиком. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"MarbleRim is a fictional FACEIT player who works rotating shifts in logistics. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"RookMote","role":"SUPPORT","base":52.4,"seed_elo":1610,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"RookMote — вымышленный игрок FACEIT: интересуется радиотехникой и собирает игровые компьютеры. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"RookMote is a fictional FACEIT player who enjoys radio electronics and builds gaming PCs. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"EmberGrit","role":"IGL","base":52.3,"seed_elo":1630,"age":31,"category":"FACEIT","talent":"ORDINARY","ru":"EmberGrit — вымышленный игрок FACEIT: занимается репетиторством и тренируется в свободные окна. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"EmberGrit is a fictional FACEIT player who tutors students and practices in free windows. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"AshenTurn","role":"ENTRY","base":52.3,"seed_elo":1655,"age":23,"category":"FACEIT","talent":"PROMISING","ru":"AshenTurn — вымышленный игрок FACEIT: занимается ремонтом электроники и играет с друзьями. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"AshenTurn is a fictional FACEIT player who repairs electronics and plays with friends. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"PloverMark","role":"AWP","base":52.3,"seed_elo":1675,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"PloverMark — вымышленный игрок FACEIT: проводит свободное время в локальном компьютерном клубе. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"PloverMark is a fictional FACEIT player who spends spare time in a local computer club. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"BirchSwivel","role":"RIFLER","base":52.2,"seed_elo":1695,"age":36,"category":"FACEIT","talent":"ORDINARY","ru":"BirchSwivel — вымышленный игрок FACEIT: работает в мастерской и выбирает короткие вечерние сессии. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"BirchSwivel is a fictional FACEIT player who works in a workshop and prefers short evening sessions. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"PineTap","role":"ENTRY","base":55.2,"seed_elo":1715,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"PineTap — вымышленный игрок FACEIT: совмещает удаленную работу и вечерние тренировки. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"PineTap is a fictional FACEIT player who combines remote work with evening practice. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"SparrowDash","role":"IGL","base":55.1,"seed_elo":1735,"age":18,"category":"FACEIT","talent":"ORDINARY","ru":"SparrowDash — вымышленный игрок FACEIT: учится в университете и пробует собирать постоянный стак. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"SparrowDash is a fictional FACEIT player who attends university and tries to build a regular stack. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"WillowPace","role":"ENTRY","base":55.1,"seed_elo":1760,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"WillowPace — вымышленный игрок FACEIT: учится на дизайнера и тренируется между проектами. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"WillowPace is a fictional FACEIT player who studies design and practices between projects. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"HollowWick","role":"IGL","base":55,"seed_elo":1780,"age":39,"category":"FACEIT","talent":"ORDINARY","ru":"HollowWick — вымышленный игрок FACEIT: вернулся в CS после перерыва и не спешит с рейтингом. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"HollowWick is a fictional FACEIT player who returned to CS after a break and is in no rush to climb. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"LarchLatch","role":"SUPPORT","base":55,"seed_elo":1800,"age":35,"category":"FACEIT","talent":"ORDINARY","ru":"LarchLatch — вымышленный игрок FACEIT: после работы играет в небольшом дружеском сообществе. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"LarchLatch is a fictional FACEIT player who plays after work in a small group of friends. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"OspreyThread","role":"AWP","base":54.9,"seed_elo":1820,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"OspreyThread — вымышленный игрок FACEIT: учится в колледже и любит короткие механические тренировки. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"OspreyThread is a fictional FACEIT player who attends college and likes short mechanical practice sessions. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"CedarFrame","role":"RIFLER","base":54.8,"seed_elo":1840,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"CedarFrame — вымышленный игрок FACEIT: работает в магазине техники и тренируется после смены. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"CedarFrame is a fictional FACEIT player who works in a tech store and practices after shifts. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"SlateRift","role":"SUPPORT","base":57.9,"seed_elo":1865,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"SlateRift — вымышленный игрок FACEIT: учится программированию и часто разбирает свои демки. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"SlateRift is a fictional FACEIT player who studies programming and frequently reviews demos. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"AspenStep","role":"IGL","base":57.8,"seed_elo":1885,"age":39,"category":"FACEIT","talent":"ORDINARY","ru":"AspenStep — вымышленный игрок FACEIT: работает в типографии и иногда играет до начала смены. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"AspenStep is a fictional FACEIT player who works at a print shop and sometimes queues before a shift. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"QuartzBeam","role":"RIFLER","base":57.7,"seed_elo":1905,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"QuartzBeam — вымышленный игрок FACEIT: работает техником и любит анализировать причины ошибок. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"QuartzBeam is a fictional FACEIT player who works as a technician and likes analyzing mistakes. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"DuskFlick","role":"AWP","base":57.7,"seed_elo":1925,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"DuskFlick — вымышленный игрок FACEIT: совмещает учебу с любительскими соревнованиями. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"DuskFlick is a fictional FACEIT player who combines studies with amateur competitions. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"CairnPry","role":"ENTRY","base":57.6,"seed_elo":1945,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"CairnPry — вымышленный игрок FACEIT: работает в строительной бригаде и играет в дни отдыха. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"CairnPry is a fictional FACEIT player who works on a construction crew and plays on days off. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"CopperWire","role":"SUPPORT","base":57.6,"seed_elo":1970,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"CopperWire — вымышленный игрок FACEIT: учится на инженера и играет после пар. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"CopperWire is a fictional FACEIT player who studies engineering and queues after classes. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"SiltRelay","role":"IGL","base":57.5,"seed_elo":1990,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"SiltRelay — вымышленный игрок FACEIT: работает в сфере обслуживания и ценит свободные выходные. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"SiltRelay is a fictional FACEIT player who works in service and values free weekends. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"OtterArc","role":"ENTRY","base":60.5,"seed_elo":2010,"age":36,"category":"FACEIT","talent":"ORDINARY","ru":"OtterArc — вымышленный игрок FACEIT: посещает вечерние курсы и катает по выходным. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"OtterArc is a fictional FACEIT player who attends evening classes and queues on weekends. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"FrostGauge","role":"AWP","base":60.5,"seed_elo":2035,"age":35,"category":"FACEIT","talent":"ORDINARY","ru":"FrostGauge — вымышленный игрок FACEIT: работает в логистике со сменным графиком. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"FrostGauge is a fictional FACEIT player who works rotating shifts in logistics. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"WheatGlide","role":"RIFLER","base":60.5,"seed_elo":2060,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"WheatGlide — вымышленный игрок FACEIT: интересуется радиотехникой и собирает игровые компьютеры. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"WheatGlide is a fictional FACEIT player who enjoys radio electronics and builds gaming PCs. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"ThistleTempo","role":"ENTRY","base":60.5,"seed_elo":2085,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"ThistleTempo — вымышленный игрок FACEIT: занимается репетиторством и тренируется в свободные окна. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"ThistleTempo is a fictional FACEIT player who tutors students and practices in free windows. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"SableTakt","role":"IGL","base":60.4,"seed_elo":2105,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"SableTakt — вымышленный игрок FACEIT: занимается ремонтом электроники и играет с друзьями. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"SableTakt is a fictional FACEIT player who repairs electronics and plays with friends. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"MossVane","role":"SUPPORT","base":60.4,"seed_elo":2130,"age":21,"category":"FACEIT","talent":"PROMISING","ru":"MossVane — вымышленный игрок FACEIT: проводит свободное время в локальном компьютерном клубе. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"MossVane is a fictional FACEIT player who spends spare time in a local computer club. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"CobaltKnot","role":"AWP","base":60.4,"seed_elo":2155,"age":23,"category":"FACEIT","talent":"TALENT","ru":"CobaltKnot — вымышленный игрок FACEIT: подрабатывает курьером и играет в свободные часы. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"CobaltKnot is a fictional FACEIT player who works part-time as a courier and plays in free hours. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"JuniperChalk","role":"RIFLER","base":63.6,"seed_elo":2180,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"JuniperChalk — вымышленный игрок FACEIT: учится на медика и не всегда может выделить целый вечер. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"JuniperChalk is a fictional FACEIT player who studies medicine and cannot always spare a full evening. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"SatinScope","role":"SUPPORT","base":63.5,"seed_elo":2200,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"SatinScope — вымышленный игрок FACEIT: работает в библиотеке и предпочитает спокойную командную игру. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"SatinScope is a fictional FACEIT player who works in a library and prefers calm team play. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"FjordSway","role":"IGL","base":63.5,"seed_elo":2225,"age":23,"category":"FACEIT","talent":"ORDINARY","ru":"FjordSway — вымышленный игрок FACEIT: работает на кухне и чаще играет поздним вечером. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"FjordSway is a fictional FACEIT player who works in a kitchen and usually plays late evenings. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"WrenDrift","role":"RIFLER","base":63.5,"seed_elo":2250,"age":18,"category":"FACEIT","talent":"ORDINARY","ru":"WrenDrift — вымышленный игрок FACEIT: учится на экономиста и ведет записи о своих матчах. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"WrenDrift is a fictional FACEIT player who studies economics and keeps notes on matches. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"TundraChalk","role":"AWP","base":63.5,"seed_elo":2275,"age":25,"category":"FACEIT","talent":"ORDINARY","ru":"TundraChalk — вымышленный игрок FACEIT: учится на архитектора и чередует игру с долгими проектами. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"TundraChalk is a fictional FACEIT player who studies architecture and alternates play with long projects. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"FernScope","role":"ENTRY","base":63.4,"seed_elo":2295,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"FernScope — вымышленный игрок FACEIT: учится в колледже и любит короткие механические тренировки. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"FernScope is a fictional FACEIT player who attends college and likes short mechanical practice sessions. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"LynxSway","role":"SUPPORT","base":63.4,"seed_elo":2320,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"LynxSway — вымышленный игрок FACEIT: работает в магазине техники и тренируется после смены. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"LynxSway is a fictional FACEIT player who works in a tech store and practices after shifts. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"HazeDrift","role":"IGL","base":66.6,"seed_elo":2345,"age":18,"category":"FACEIT","talent":"ORDINARY","ru":"HazeDrift — вымышленный игрок FACEIT: учится программированию и часто разбирает свои демки. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"HazeDrift is a fictional FACEIT player who studies programming and frequently reviews demos. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"DunePulse","role":"ENTRY","base":66.6,"seed_elo":2370,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"DunePulse — вымышленный игрок FACEIT: работает в типографии и иногда играет до начала смены. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"DunePulse is a fictional FACEIT player who works at a print shop and sometimes queues before a shift. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"BorealSkein","role":"AWP","base":66.5,"seed_elo":2390,"age":28,"category":"FACEIT","talent":"PROMISING","ru":"BorealSkein — вымышленный игрок FACEIT: работает техником и любит анализировать причины ошибок. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"BorealSkein is a fictional FACEIT player who works as a technician and likes analyzing mistakes. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"CinderRidge","role":"ENTRY","base":66.5,"seed_elo":2415,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"CinderRidge — вымышленный игрок FACEIT: совмещает учебу с любительскими соревнованиями. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"CinderRidge is a fictional FACEIT player who combines studies with amateur competitions. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"RavenHold","role":"AWP","base":66.5,"seed_elo":2440,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"RavenHold — вымышленный игрок FACEIT: работает в строительной бригаде и играет в дни отдыха. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"RavenHold is a fictional FACEIT player who works on a construction crew and plays on days off. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"SaffronShift","role":"RIFLER","base":66.5,"seed_elo":2465,"age":20,"category":"FACEIT","talent":"ORDINARY","ru":"SaffronShift — вымышленный игрок FACEIT: учится на инженера и играет после пар. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"SaffronShift is a fictional FACEIT player who studies engineering and queues after classes. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"SeaglassLoop","role":"ENTRY","base":66.4,"seed_elo":2485,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"SeaglassLoop — вымышленный игрок FACEIT: работает в сфере обслуживания и ценит свободные выходные. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"SeaglassLoop is a fictional FACEIT player who works in service and values free weekends. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"BrambleTrace","role":"IGL","base":69.6,"seed_elo":2515,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"BrambleTrace — вымышленный игрок FACEIT: учится в университете и пробует собирать постоянный стак. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"BrambleTrace is a fictional FACEIT player who attends university and tries to build a regular stack. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"ClayHush","role":"SUPPORT","base":69.6,"seed_elo":2545,"age":24,"category":"FACEIT","talent":"ORDINARY","ru":"ClayHush — вымышленный игрок FACEIT: учится на дизайнера и тренируется между проектами. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"ClayHush is a fictional FACEIT player who studies design and practices between projects. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"MartenTide","role":"AWP","base":69.7,"seed_elo":2575,"age":39,"category":"FACEIT","talent":"ORDINARY","ru":"MartenTide — вымышленный игрок FACEIT: вернулся в CS после перерыва и не спешит с рейтингом. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"MartenTide is a fictional FACEIT player who returned to CS after a break and is in no rush to climb. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"VioletCrate","role":"RIFLER","base":69.7,"seed_elo":2605,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"VioletCrate — вымышленный игрок FACEIT: после работы играет в небольшом дружеском сообществе. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"VioletCrate is a fictional FACEIT player who plays after work in a small group of friends. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"ReedRim","role":"SUPPORT","base":69.6,"seed_elo":2630,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"ReedRim — вымышленный игрок FACEIT: работает в офисе и планирует игровые сессии заранее. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"ReedRim is a fictional FACEIT player who works in an office and plans gaming sessions in advance. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"HeronMote","role":"IGL","base":69.7,"seed_elo":2660,"age":29,"category":"FACEIT","talent":"ORDINARY","ru":"HeronMote — вымышленный игрок FACEIT: занимается фото и видеомонтажом на заказ. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"HeronMote is a fictional FACEIT player who works freelance in photography and video editing. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"AlderGrit","role":"RIFLER","base":69.7,"seed_elo":2690,"age":20,"category":"FACEIT","talent":"PROMISING","ru":"AlderGrit — вымышленный игрок FACEIT: подрабатывает курьером и играет в свободные часы. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"AlderGrit is a fictional FACEIT player who works part-time as a courier and plays in free hours. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"MicaTurn","role":"AWP","base":72.9,"seed_elo":2720,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"MicaTurn — вымышленный игрок FACEIT: учится на медика и не всегда может выделить целый вечер. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"MicaTurn is a fictional FACEIT player who studies medicine and cannot always spare a full evening. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"KiteMark","role":"ENTRY","base":72.9,"seed_elo":2750,"age":41,"category":"FACEIT","talent":"ORDINARY","ru":"KiteMark — вымышленный игрок FACEIT: работает в библиотеке и предпочитает спокойную командную игру. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"KiteMark is a fictional FACEIT player who works in a library and prefers calm team play. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"CrescentSwivel","role":"SUPPORT","base":72.9,"seed_elo":2780,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"CrescentSwivel — вымышленный игрок FACEIT: работает на кухне и чаще играет поздним вечером. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"CrescentSwivel is a fictional FACEIT player who works in a kitchen and usually plays late evenings. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"IrisTap","role":"IGL","base":73,"seed_elo":2810,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"IrisTap — вымышленный игрок FACEIT: учится на экономиста и ведет записи о своих матчах. В Counter-Strike мечтает попробовать открытые квалификации, если удастся собрать дисциплинированную пятерку. Его результаты и знакомства определяются игровыми событиями.","en":"IrisTap is a fictional FACEIT player who studies economics and keeps notes on matches. In Counter-Strike, this player hopes to try open qualifiers if a disciplined five-player roster comes together. Results and relationships develop through simulated events."},
	{"name":"MapleDash","role":"ENTRY","base":73,"seed_elo":2840,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"MapleDash — вымышленный игрок FACEIT: учится на архитектора и чередует игру с долгими проектами. В Counter-Strike разбирает первые контакты и учится вовремя ждать флешку от команды. Его результаты и знакомства определяются игровыми событиями.","en":"MapleDash is a fictional FACEIT player who studies architecture and alternates play with long projects. In Counter-Strike, this player reviews opening contacts and learns to wait for team flashes. Results and relationships develop through simulated events."},
	{"name":"FallowPace","role":"AWP","base":72.9,"seed_elo":2865,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"FallowPace — вымышленный игрок FACEIT: учится в колледже и любит короткие механические тренировки. В Counter-Strike отрабатывает быстрый переход на винтовку, когда снайперская роль занята. Его результаты и знакомства определяются игровыми событиями.","en":"FallowPace is a fictional FACEIT player who attends college and likes short mechanical practice sessions. In Counter-Strike, this player practices switching to a rifle quickly when the sniper role is occupied. Results and relationships develop through simulated events."},
	{"name":"FlintWick","role":"RIFLER","base":73,"seed_elo":2895,"age":32,"category":"FACEIT","talent":"ORDINARY","ru":"FlintWick — вымышленный игрок FACEIT: работает в магазине техники и тренируется после смены. В Counter-Strike пытается расширить пул карт, чтобы не зависеть от привычных позиций. Его результаты и знакомства определяются игровыми событиями.","en":"FlintWick is a fictional FACEIT player who works in a tech store and practices after shifts. In Counter-Strike, this player tries to expand the map pool rather than rely on familiar positions. Results and relationships develop through simulated events."},
	{"name":"MarbleLatch","role":"ENTRY","base":76.1,"seed_elo":2925,"age":21,"category":"FACEIT","talent":"ORDINARY","ru":"MarbleLatch — вымышленный игрок FACEIT: учится программированию и часто разбирает свои демки. В Counter-Strike хочет перестать повторять одну и ту же ошибку на ретейках. Его результаты и знакомства определяются игровыми событиями.","en":"MarbleLatch is a fictional FACEIT player who studies programming and frequently reviews demos. In Counter-Strike, this player wants to stop repeating the same mistake on retakes. Results and relationships develop through simulated events."},
	{"name":"RookThread","role":"IGL","base":76.2,"seed_elo":2955,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"RookThread — вымышленный игрок FACEIT: интересуется радиотехникой и собирает игровые компьютеры. В Counter-Strike учится давать короткие коллы, распределять экономику и слушать партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"RookThread is a fictional FACEIT player who enjoys radio electronics and builds gaming PCs. In Counter-Strike, this player learns concise calls, economy management and listening to teammates. Results and relationships develop through simulated events."},
	{"name":"EmberFrame","role":"SUPPORT","base":76.2,"seed_elo":2985,"age":26,"category":"FACEIT","talent":"ORDINARY","ru":"EmberFrame — вымышленный игрок FACEIT: занимается репетиторством и тренируется в свободные окна. В Counter-Strike собирает заметки по таймингам и учится играть с разными типами партнеров. Его результаты и знакомства определяются игровыми событиями.","en":"EmberFrame is a fictional FACEIT player who tutors students and practices in free windows. In Counter-Strike, this player keeps timing notes and learns to play with different kinds of teammates. Results and relationships develop through simulated events."},
	{"name":"AshenRift","role":"AWP","base":76.5,"seed_elo":3030,"age":34,"category":"FACEIT","talent":"ORDINARY","ru":"AshenRift — вымышленный игрок FACEIT: занимается ремонтом электроники и играет с друзьями. В Counter-Strike тренирует дисциплину первого выстрела и выбирает позиции с безопасным отходом. Его результаты и знакомства определяются игровыми событиями.","en":"AshenRift is a fictional FACEIT player who repairs electronics and plays with friends. In Counter-Strike, this player practices first-shot discipline and positions with safe exits. Results and relationships develop through simulated events."},
	{"name":"PloverStep","role":"RIFLER","base":77.1,"seed_elo":3095,"age":19,"category":"FACEIT","talent":"ORDINARY","ru":"PloverStep — вымышленный игрок FACEIT: проводит свободное время в локальном компьютерном клубе. В Counter-Strike отрабатывает движение и префайры, но не хочет превращать игру в бесконечный гринд. Его результаты и знакомства определяются игровыми событиями.","en":"PloverStep is a fictional FACEIT player who spends spare time in a local computer club. In Counter-Strike, this player practices movement and prefires without turning play into an endless grind. Results and relationships develop through simulated events."},
	{"name":"BirchBeam","role":"SUPPORT","base":77.6,"seed_elo":3155,"age":31,"category":"FACEIT","talent":"ORDINARY","ru":"BirchBeam — вымышленный игрок FACEIT: работает в мастерской и выбирает короткие вечерние сессии. В Counter-Strike старается запоминать полезные гранаты и создавать пространство для напарников. Его результаты и знакомства определяются игровыми событиями.","en":"BirchBeam is a fictional FACEIT player who works in a workshop and prefers short evening sessions. In Counter-Strike, this player tries to remember useful utility and create space for teammates. Results and relationships develop through simulated events."},
	{"name":"PineFlick","role":"IGL","base":78.2,"seed_elo":3220,"age":35,"category":"FACEIT","talent":"ORDINARY","ru":"PineFlick — вымышленный игрок FACEIT: совмещает удаленную работу и вечерние тренировки. В Counter-Strike стремится к более понятным решениям в поздних раундах, без лишних споров. Его результаты и знакомства определяются игровыми событиями.","en":"PineFlick is a fictional FACEIT player who combines remote work with evening practice. In Counter-Strike, this player aims for clearer late-round decisions without unnecessary arguments. Results and relationships develop through simulated events."},
	{"name":"SparrowPry","role":"RIFLER","base":81,"seed_elo":3280,"age":22,"category":"FACEIT","talent":"ORDINARY","ru":"SparrowPry — вымышленный игрок FACEIT: учится в университете и пробует собирать постоянный стак. В Counter-Strike работает над контролем спрея и учится не терять концентрацию после проигранного раунда. Его результаты и знакомства определяются игровыми событиями.","en":"SparrowPry is a fictional FACEIT player who attends university and tries to build a regular stack. In Counter-Strike, this player works on spray control and staying focused after losing a round. Results and relationships develop through simulated events."},
	{"name":"WillowWire","role":"AWP","base":81,"seed_elo":3345,"age":27,"category":"FACEIT","talent":"ORDINARY","ru":"WillowWire — вымышленный игрок FACEIT: учится на дизайнера и тренируется между проектами. В Counter-Strike пытается улучшить смену позиции после выстрела и чтение экономики соперников. Его результаты и знакомства определяются игровыми событиями.","en":"WillowWire is a fictional FACEIT player who studies design and practices between projects. In Counter-Strike, this player tries to improve repositioning after shots and reading enemy economy. Results and relationships develop through simulated events."},
	{"name":"HollowRelay","role":"ENTRY","base":81,"seed_elo":3405,"age":40,"category":"FACEIT","talent":"ORDINARY","ru":"HollowRelay — вымышленный игрок FACEIT: вернулся в CS после перерыва и не спешит с рейтингом. В Counter-Strike хочет увереннее открывать раунды и перестать форсировать невыгодные дуэли. Его результаты и знакомства определяются игровыми событиями.","en":"HollowRelay is a fictional FACEIT player who returned to CS after a break and is in no rush to climb. In Counter-Strike, this player wants to open rounds confidently and stop forcing unfavorable duels. Results and relationships develop through simulated events."},
	{"name":"LarchArc","role":"SUPPORT","base":81,"seed_elo":3470,"age":30,"category":"FACEIT","talent":"ORDINARY","ru":"LarchArc — вымышленный игрок FACEIT: после работы играет в небольшом дружеском сообществе. В Counter-Strike хочет надежно разменивать напарников вместо погонь за личной статистикой. Его результаты и знакомства определяются игровыми событиями.","en":"LarchArc is a fictional FACEIT player who plays after work in a small group of friends. In Counter-Strike, this player wants to trade teammates reliably rather than chase personal statistics. Results and relationships develop through simulated events."},
	{"name":"VJLink","role":"RIFLER","base":48,"seed_elo":1450,"age":32,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",43,86,74],"media_goal":["Собрать постоянный вечерний стак и перестать отдавать решающие раунды","Build a regular evening stack and stop dropping deciding rounds"],"legend_stats":{"start":[52,49,53,50,53,44,48,43,46,50],"caps":[66,65,70,64,69,62,64,65,62,67],"maps":[42,49,43,50,44],"consistency":44,"potential":65,"style":"Длинные вечерние миксы"},"media_style_en":"Long evening stacks","ru":"VJLink — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Длинные вечерние миксы. Цель персонажа — собрать постоянный вечерний стак и перестать отдавать решающие раунды. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"VJLink is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Long evening stacks. Their in-game goal is to build a regular evening stack and stop dropping deciding rounds. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Руки Базуки","role":"SUPPORT","base":30,"seed_elo":650,"age":30,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",59,80,48],"media_goal":["Освоить базовые гранаты и заработать первую тысячу ELO","Learn basic utility and earn the first thousand Elo"],"legend_stats":{"start":[27,24,28,27,30,34,33,39,36,33],"caps":[48,50,47,50,52,52,55,53,55,54],"maps":[27,34,28,35,29],"consistency":29,"potential":51,"style":"Первые шаги в командной игре"},"media_style_en":"Learning team fundamentals","ru":"Руки Базуки — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Первые шаги в командной игре. Цель персонажа — освоить базовые гранаты и заработать первую тысячу ELO. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Руки Базуки is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Learning team fundamentals. Their in-game goal is to learn basic utility and earn the first thousand Elo. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Олег Монгол","role":"SUPPORT","base":26,"seed_elo":650,"age":40,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["CALM",77,63,29],"media_goal":["Научиться уверенно играть одну карту с друзьями","Learn to play one map confidently with friends"],"legend_stats":{"start":[25,22,21,25,23,32,31,32,34,26],"caps":[42,44,41,44,41,46,49,47,49,43],"maps":[26,20,27,21,28],"consistency":28,"potential":44,"style":"Неспешные дружеские игры"},"media_style_en":"Relaxed friendly games","ru":"Олег Монгол — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Неспешные дружеские игры. Цель персонажа — научиться уверенно играть одну карту с друзьями. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Олег Монгол is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Relaxed friendly games. Their in-game goal is to learn to play one map confidently with friends. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"removed":true}, # Reserved historical slot; never reuse this identity.
	{"name":"Юрий Хованский","role":"IGL","base":41,"seed_elo":1050,"age":36,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",54,66,50],"media_goal":["Разобраться в экономике раундов и собрать свой микс","Master round economy and build a regular mix"],"legend_stats":{"start":[36,34,38,37,37,51,46,49,51,41],"caps":[58,55,57,55,58,66,61,63,63,60],"maps":[47,41,35,42,36],"consistency":39,"potential":59,"style":"Коллы и экономика"},"media_style_en":"Calls and economy","ru":"Юрий Хованский — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Коллы и экономика. Цель персонажа — разобраться в экономике раундов и собрать свой микс. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Юрий Хованский is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Calls and economy. Their in-game goal is to master round economy and build a regular mix. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Maddyson","role":"RIFLER","base":48,"seed_elo":1450,"age":38,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["RESERVED",68,39,52],"media_goal":["Вернуть стабильную стрельбу без бесконечного гринда","Regain reliable aim without endless grinding"],"legend_stats":{"start":[52,49,53,50,53,44,48,43,46,50],"caps":[66,65,70,64,69,62,64,65,62,67],"maps":[44,51,45,52,46],"consistency":49,"potential":65,"style":"Спокойные соло-очереди"},"media_style_en":"Quiet solo queues","ru":"Maddyson — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Спокойные соло-очереди. Цель персонажа — вернуть стабильную стрельбу без бесконечного гринда. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Maddyson is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Quiet solo queues. Their in-game goal is to regain reliable aim without endless grinding. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Дмитрий Ларин","role":"IGL","base":37,"seed_elo":900,"age":38,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",74,45,46],"media_goal":["Найти собственную тактику и вести разбор сложных раундов","Find a personal tactical system and review difficult rounds"],"legend_stats":{"start":[31,29,33,32,37,46,41,44,46,41],"caps":[52,54,51,54,57,60,60,57,62,59],"maps":[36,43,37,31,38],"consistency":39,"potential":56,"style":"Разбор решений"},"media_style_en":"Decision review","ru":"Дмитрий Ларин — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Разбор решений. Цель персонажа — найти собственную тактику и вести разбор сложных раундов. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Дмитрий Ларин is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Decision review. Their in-game goal is to find a personal tactical system and review difficult rounds. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Сергей Дружко","role":"SUPPORT","base":29,"seed_elo":700,"age":39,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["CALM",86,53,28],"media_goal":["Освоить позиции защиты и помогать молодым напарникам","Learn defensive positions and help younger teammates"],"legend_stats":{"start":[28,25,24,28,26,35,34,35,37,29],"caps":[42,44,41,44,41,46,49,47,49,43],"maps":[31,25,32,26,33],"consistency":33,"potential":44,"style":"Терпеливая поддержка"},"media_style_en":"Patient support","ru":"Сергей Дружко — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Терпеливая поддержка. Цель персонажа — освоить позиции защиты и помогать молодым напарникам. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Сергей Дружко is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Patient support. Their in-game goal is to learn defensive positions and help younger teammates. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Александр Шпак","role":"ENTRY","base":34,"seed_elo":800,"age":37,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",59,68,55],"media_goal":["Выстроить регулярные короткие тренировки и улучшить первые контакты","Build short regular practice sessions and improve opening fights"],"legend_stats":{"start":[39,43,36,39,36,30,31,30,28,32],"caps":[52,50,49,54,48,47,43,46,48,45],"maps":[39,33,40,34,28],"consistency":33,"potential":48,"style":"Тренировочная дисциплина"},"media_style_en":"Practice discipline","ru":"Александр Шпак — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Тренировочная дисциплина. Цель персонажа — выстроить регулярные короткие тренировки и улучшить первые контакты. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Александр Шпак is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Practice discipline. Their in-game goal is to build short regular practice sessions and improve opening fights. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Стримерша Карина","role":"SUPPORT","base":43,"seed_elo":1200,"age":29,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",49,73,71],"media_goal":["Найти постоянную пятёрку и увереннее играть ретейки","Find a regular five and improve retakes"],"legend_stats":{"start":[41,38,42,41,39,48,47,53,50,42],"caps":[63,60,62,60,62,67,65,68,65,64],"maps":[38,45,39,46,40],"consistency":40,"potential":63,"style":"Активные командные миксы"},"media_style_en":"Active team stacks","ru":"Стримерша Карина — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Активные командные миксы. Цель персонажа — найти постоянную пятёрку и увереннее играть ретейки. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Стримерша Карина is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Active team stacks. Their in-game goal is to find a regular five and improve retakes. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Marmok","role":"RIFLER","base":52,"seed_elo":1650,"age":35,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",70,83,60],"media_goal":["Попробовать необычные позиции, но выигрывать за счёт точных разменов","Try creative positions while winning through reliable trades"],"legend_stats":{"start":[56,53,57,54,57,48,52,47,50,54],"caps":[73,72,77,71,76,69,71,72,69,74],"maps":[50,57,51,58,52],"consistency":53,"potential":72,"style":"Творческие миксы"},"media_style_en":"Creative stacks","ru":"Marmok — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Творческие миксы. Цель персонажа — попробовать необычные позиции, но выигрывать за счёт точных разменов. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Marmok is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Creative stacks. Their in-game goal is to try creative positions while winning through reliable trades. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Kuplinov","role":"SUPPORT","base":44,"seed_elo":1200,"age":38,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["CALM",89,67,44],"media_goal":["Играть в удовольствие и постепенно освоить весь пул карт","Enjoy the game while gradually learning the map pool"],"legend_stats":{"start":[41,38,42,41,44,48,47,53,50,47],"caps":[61,63,60,63,65,65,68,66,68,67],"maps":[45,39,46,40,47],"consistency":48,"potential":64,"style":"Размеренная командная игра"},"media_style_en":"Measured team play","ru":"Kuplinov — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Размеренная командная игра. Цель персонажа — играть в удовольствие и постепенно освоить весь пул карт. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Kuplinov is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Measured team play. Their in-game goal is to enjoy the game while gradually learning the map pool. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Wylsacom","role":"IGL","base":39,"seed_elo":1000,"age":40,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",81,64,49],"media_goal":["Найти удобные настройки и научиться читать экономику соперников","Find comfortable settings and learn to read opponents' economy"],"legend_stats":{"start":[35,33,32,36,36,50,45,43,50,40],"caps":[55,57,54,57,55,63,63,60,65,57],"maps":[43,37,44,38,45],"consistency":42,"potential":58,"style":"Методичный разбор настроек"},"media_style_en":"Methodical setup review","ru":"Wylsacom — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Методичный разбор настроек. Цель персонажа — найти удобные настройки и научиться читать экономику соперников. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Wylsacom is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Methodical setup review. Their in-game goal is to find comfortable settings and learn to read opponents' economy. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Дима Масленников","role":"ENTRY","base":42,"seed_elo":1150,"age":32,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",65,76,72],"media_goal":["Выиграть любительский кубок через подготовку, а не случайные хайлайты","Earn an amateur cup through preparation rather than lucky highlights"],"legend_stats":{"start":[47,51,44,47,44,38,39,38,36,40],"caps":[66,64,63,68,62,61,57,60,62,59],"maps":[36,43,37,44,38],"consistency":42,"potential":62,"style":"Решительные выходы"},"media_style_en":"Decisive entries","ru":"Дима Масленников — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Решительные выходы. Цель персонажа — выиграть любительский кубок через подготовку, а не случайные хайлайты. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Дима Масленников is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Decisive entries. Their in-game goal is to earn an amateur cup through preparation rather than lucky highlights. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Влад А4","role":"SUPPORT","base":38,"seed_elo":950,"age":30,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",62,89,66],"media_goal":["Собрать команду для открытой квалификации и довести её до конца","Build a team for an open qualifier and finish the run"],"legend_stats":{"start":[36,33,37,36,34,43,42,48,45,37],"caps":[58,55,57,55,57,62,60,63,60,59],"maps":[35,42,36,43,37],"consistency":38,"potential":58,"style":"Дружеские челленджи"},"media_style_en":"Friendly challenges","ru":"Влад А4 — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Дружеские челленджи. Цель персонажа — собрать команду для открытой квалификации и довести её до конца. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Влад А4 is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Friendly challenges. Their in-game goal is to build a team for an open qualifier and finish the run. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Литвин","role":"ENTRY","base":41,"seed_elo":1100,"age":27,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",42,81,77],"media_goal":["Научиться ждать флешки и открывать раунды с командой","Learn to wait for flashes and open rounds with the team"],"legend_stats":{"start":[45,49,42,50,42,36,37,36,39,38],"caps":[64,67,66,66,65,59,60,63,60,62],"maps":[41,35,42,36,43],"consistency":37,"potential":63,"style":"Быстрые первые контакты"},"media_style_en":"Fast opening fights","ru":"Литвин — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Быстрые первые контакты. Цель персонажа — научиться ждать флешки и открывать раунды с командой. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Литвин is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Fast opening fights. Their in-game goal is to learn to wait for flashes and open rounds with the team. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Ивангай","role":"RIFLER","base":45,"seed_elo":1250,"age":30,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["CALM",76,56,52],"media_goal":["Постепенно восстановить форму и найти комфортный ритм игры","Gradually rebuild form and find a comfortable rhythm"],"legend_stats":{"start":[51,43,52,44,52,43,42,42,40,49],"caps":[68,67,67,66,71,64,66,62,64,69],"maps":[48,42,49,43,50],"consistency":47,"potential":66,"style":"Возвращение в соревновательные игры"},"media_style_en":"Competitive return","ru":"Ивангай — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Возвращение в соревновательные игры. Цель персонажа — постепенно восстановить форму и найти комфортный ритм игры. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Ивангай is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Competitive return. Their in-game goal is to gradually rebuild form and find a comfortable rhythm. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"TheBrianMaps","role":"SUPPORT","base":40,"seed_elo":1050,"age":27,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",73,82,57],"media_goal":["Освоить полезные гранаты и собрать команду для весёлых миксов","Learn useful grenades and assemble a friendly stack"],"legend_stats":{"start":[39,36,35,39,37,46,45,46,48,40],"caps":[60,62,59,62,59,64,67,65,67,61],"maps":[46,40,34,41,35],"consistency":41,"potential":62,"style":"Креативная поддержка"},"media_style_en":"Creative support","ru":"TheBrianMaps — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Креативная поддержка. Цель персонажа — освоить полезные гранаты и собрать команду для весёлых миксов. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"TheBrianMaps is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Creative support. Their in-game goal is to learn useful grenades and assemble a friendly stack. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Сыендук","role":"IGL","base":43,"seed_elo":1200,"age":33,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",78,75,54],"media_goal":["Давать короткие понятные коллы и не теряться в поздних раундах","Make clear concise calls and stay composed late in rounds"],"legend_stats":{"start":[36,39,38,37,42,51,51,49,51,46],"caps":[61,58,60,63,61,69,64,66,71,63],"maps":[39,46,40,47,41],"consistency":45,"potential":63,"style":"Связь внутри команды"},"media_style_en":"Team communication","ru":"Сыендук — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Связь внутри команды. Цель персонажа — давать короткие понятные коллы и не теряться в поздних раундах. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Сыендук is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Team communication. Their in-game goal is to make clear concise calls and stay composed late in rounds. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Utopia Show","role":"IGL","base":42,"seed_elo":1150,"age":33,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",91,54,65],"media_goal":["Разбирать причины поражений и расширять набор командных решений","Study defeats and expand the team's tactical options"],"legend_stats":{"start":[37,35,39,38,38,52,47,50,52,42],"caps":[63,60,62,60,63,71,66,68,68,65],"maps":[41,48,42,36,43],"consistency":46,"potential":64,"style":"Исследование тактики"},"media_style_en":"Tactical investigation","ru":"Utopia Show — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Исследование тактики. Цель персонажа — разбирать причины поражений и расширять набор командных решений. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Utopia Show is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Tactical investigation. Their in-game goal is to study defeats and expand the team's tactical options. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Mellstroy","role":"RIFLER","base":39,"seed_elo":1000,"age":28,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",47,80,70],"media_goal":["Стабильно играть обычные рейтинговые матчи и освоить командную дисциплину","Play regular ranked games consistently and learn team discipline"],"legend_stats":{"start":[43,40,44,41,44,35,39,34,37,41],"caps":[61,60,65,59,64,57,59,60,57,62],"maps":[41,35,42,36,43],"consistency":36,"potential":60,"style":"Медийные миксы"},"media_style_en":"Creator stacks","ru":"Mellstroy — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Медийные миксы. Цель персонажа — стабильно играть обычные рейтинговые матчи и освоить командную дисциплину. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Mellstroy is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Creator stacks. Their in-game goal is to play regular ranked games consistently and learn team discipline. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Некоглай","role":"ENTRY","base":46,"seed_elo":1300,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",50,70,78],"media_goal":["Улучшить движение и научиться сохранять форму на длинной дистанции","Improve movement and keep form over a long run"],"legend_stats":{"start":[52,51,49,52,49,43,39,43,41,45],"caps":[71,74,68,73,72,66,67,65,67,69],"maps":[51,45,52,46,40],"consistency":44,"potential":69,"style":"Темповые дуэли"},"media_style_en":"Fast-paced duels","ru":"Некоглай — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Темповые дуэли. Цель персонажа — улучшить движение и научиться сохранять форму на длинной дистанции. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Некоглай is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Fast-paced duels. Their in-game goal is to improve movement and keep form over a long run. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Эдвард Бил","role":"ENTRY","base":37,"seed_elo":900,"age":30,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",46,73,61],"media_goal":["Перейти от отдельных удачных раундов к стабильным командным выходам","Turn occasional good rounds into consistent team entries"],"legend_stats":{"start":[45,44,37,45,37,36,32,31,34,33],"caps":[60,63,57,62,56,55,56,54,56,53],"maps":[32,39,33,40,34],"consistency":34,"potential":57,"style":"Контролируемый темп"},"media_style_en":"Controlled pace","ru":"Эдвард Бил — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Контролируемый темп. Цель персонажа — перейти от отдельных удачных раундов к стабильным командным выходам. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Эдвард Бил is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Controlled pace. Their in-game goal is to turn occasional good rounds into consistent team entries. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Амиран Сардаров","role":"IGL","base":36,"seed_elo":900,"age":40,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["CALM",75,78,50],"media_goal":["Найти постоянную группу игроков и выработать понятные коллы","Find a regular group and develop clear calls"],"legend_stats":{"start":[29,32,31,30,35,44,44,42,44,39],"caps":[52,49,51,54,52,60,55,57,62,54],"maps":[34,41,35,42,36],"consistency":38,"potential":54,"style":"Организация миксов"},"media_style_en":"Stack organization","ru":"Амиран Сардаров — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Организация миксов. Цель персонажа — найти постоянную группу игроков и выработать понятные коллы. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Амиран Сардаров is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Stack organization. Their in-game goal is to find a regular group and develop clear calls. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Даня Милохин","role":"ENTRY","base":36,"seed_elo":900,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",57,84,59],"media_goal":["Поставить движение и постепенно подняться с начальных уровней","Build movement fundamentals and climb from the lower levels"],"legend_stats":{"start":[43,42,40,43,35,34,30,34,32,31],"caps":[66,64,63,63,62,61,57,60,57,59],"maps":[37,31,38,32,39],"consistency":35,"potential":61,"style":"Обучение механике"},"media_style_en":"Learning mechanics","ru":"Даня Милохин — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Обучение механике. Цель персонажа — поставить движение и постепенно подняться с начальных уровней. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Даня Милохин is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Learning mechanics. Their in-game goal is to build movement fundamentals and climb from the lower levels. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Сатир","role":"SUPPORT","base":44,"seed_elo":1200,"age":35,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",72,77,57],"media_goal":["Научиться подстраиваться под разные стили напарников","Learn to adapt to different teammates' styles"],"legend_stats":{"start":[39,41,40,44,42,46,50,51,53,45],"caps":[60,62,64,62,64,64,67,70,67,66],"maps":[48,42,49,43,50],"consistency":45,"potential":64,"style":"Гибкая командная роль"},"media_style_en":"Flexible team role","ru":"Сатир — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Гибкая командная роль. Цель персонажа — научиться подстраиваться под разные стили напарников. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Сатир is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Flexible team role. Their in-game goal is to learn to adapt to different teammates' styles. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Джарахов","role":"SUPPORT","base":43,"seed_elo":1150,"age":32,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["LOYAL",76,88,58],"media_goal":["Сыграться с постоянным дуо и научиться полезным ретейкам","Develop a regular duo and learn useful retakes"],"legend_stats":{"start":[40,37,41,40,43,47,46,52,49,46],"caps":[59,61,58,61,63,63,66,64,66,65],"maps":[37,44,38,45,39],"consistency":45,"potential":62,"style":"Взаимодействие в пати"},"media_style_en":"Party coordination","ru":"Джарахов — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Взаимодействие в пати. Цель персонажа — сыграться с постоянным дуо и научиться полезным ретейкам. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Джарахов is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Party coordination. Their in-game goal is to develop a regular duo and learn useful retakes. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Big Russian Boss","role":"AWP","base":40,"seed_elo":1050,"age":34,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["RESERVED",70,52,55],"media_goal":["Освоить AWP и уверенно держать длинные линии","Learn the AWP and hold long angles confidently"],"legend_stats":{"start":[47,48,30,41,45,45,45,34,37,43],"caps":[63,66,55,61,61,62,65,57,59,60],"maps":[37,44,38,45,39],"consistency":41,"potential":60,"style":"Терпеливые снайперские позиции"},"media_style_en":"Patient sniper positions","ru":"Big Russian Boss — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Терпеливые снайперские позиции. Цель персонажа — освоить AWP и уверенно держать длинные линии. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Big Russian Boss is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Patient sniper positions. Their in-game goal is to learn the AWP and hold long angles confidently. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Данила Поперечный","role":"IGL","base":43,"seed_elo":1200,"age":32,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",76,72,61],"media_goal":["Научиться вести команду без лишних споров и исправлять ошибки","Learn to lead without needless arguments and fix mistakes"],"legend_stats":{"start":[36,39,38,37,42,51,51,49,51,46],"caps":[62,59,61,64,62,70,65,67,72,64],"maps":[43,37,44,38,45],"consistency":45,"potential":64,"style":"Коммуникация и разбор ошибок"},"media_style_en":"Communication and review","ru":"Данила Поперечный — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Коммуникация и разбор ошибок. Цель персонажа — научиться вести команду без лишних споров и исправлять ошибки. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Данила Поперечный is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Communication and review. Their in-game goal is to learn to lead without needless arguments and fix mistakes. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Николай Соболев","role":"IGL","base":40,"seed_elo":1050,"age":33,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",84,62,60],"media_goal":["Создать набор простых тактик и проверить его в рейтинге","Build a set of simple tactics and test it in ranked"],"legend_stats":{"start":[35,33,37,36,36,50,45,48,50,40],"caps":[60,57,59,57,60,68,63,65,65,62],"maps":[43,37,44,38,45],"consistency":43,"potential":61,"style":"Структура раундов"},"media_style_en":"Round structure","ru":"Николай Соболев — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Структура раундов. Цель персонажа — создать набор простых тактик и проверить его в рейтинге. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Николай Соболев is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Round structure. Their in-game goal is to build a set of simple tactics and test it in ranked. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"MrBeast","role":"IGL","base":34,"seed_elo":800,"age":28,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",83,91,82],"media_goal":["Собрать дружескую пятёрку и заслужить место на любительском турнире","Build a friendly five and earn a place at an amateur event"],"legend_stats":{"start":[26,29,28,32,32,41,41,39,46,36],"caps":[53,55,57,55,58,61,61,63,63,60],"maps":[40,34,28,35,29],"consistency":37,"potential":58,"style":"Командные проекты"},"media_style_en":"Team projects","ru":"MrBeast — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Командные проекты. Цель персонажа — собрать дружескую пятёрку и заслужить место на любительском турнире. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"MrBeast is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Team projects. Their in-game goal is to build a friendly five and earn a place at an amateur event. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"PewDiePie","role":"RIFLER","base":46,"seed_elo":1300,"age":37,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["CALM",82,55,47],"media_goal":["Играть без давления и постепенно улучшать стабильность на картах","Play without pressure and gradually improve map consistency"],"legend_stats":{"start":[52,44,53,45,53,44,43,43,41,50],"caps":[67,66,66,65,70,63,65,61,63,68],"maps":[42,49,43,50,44],"consistency":49,"potential":65,"style":"Свободный игровой график"},"media_style_en":"Flexible gaming routine","ru":"PewDiePie — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Свободный игровой график. Цель персонажа — играть без давления и постепенно улучшать стабильность на картах. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"PewDiePie is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Flexible gaming routine. Their in-game goal is to play without pressure and gradually improve map consistency. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"IShowSpeed","role":"ENTRY","base":35,"seed_elo":850,"age":21,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",39,90,81],"media_goal":["Научиться контролировать темп и выигрывать дуэли с поддержкой команды","Learn to control pace and win fights with team support"],"legend_stats":{"start":[43,42,35,43,35,34,30,29,32,31],"caps":[66,69,63,68,62,61,62,60,62,59],"maps":[34,41,35,29,36],"consistency":31,"potential":63,"style":"Энергичные первые контакты"},"media_style_en":"Energetic opening fights","ru":"IShowSpeed — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Энергичные первые контакты. Цель персонажа — научиться контролировать темп и выигрывать дуэли с поддержкой команды. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"IShowSpeed is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Energetic opening fights. Their in-game goal is to learn to control pace and win fights with team support. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"KSI","role":"ENTRY","base":42,"seed_elo":1150,"age":33,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",58,79,80],"media_goal":["Развить реакцию и заслужить победу на любительском кубке","Develop reactions and earn an amateur cup win"],"legend_stats":{"start":[47,51,44,47,44,38,39,38,36,40],"caps":[69,67,66,71,65,64,60,63,65,62],"maps":[44,38,45,39,46],"consistency":41,"potential":65,"style":"Соревновательные дуэли"},"media_style_en":"Competitive duels","ru":"KSI — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Соревновательные дуэли. Цель персонажа — развить реакцию и заслужить победу на любительском кубке. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"KSI is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Competitive duels. Their in-game goal is to develop reactions and earn an amateur cup win. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Logan Paul","role":"ENTRY","base":39,"seed_elo":1000,"age":31,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",58,80,75],"media_goal":["Подтянуть стрельбу и научиться распределять нагрузку между матчами","Improve shooting and manage workload between games"],"legend_stats":{"start":[46,45,43,46,38,37,33,37,35,34],"caps":[67,65,64,64,63,62,58,61,58,60],"maps":[44,38,45,39,33],"consistency":38,"potential":62,"style":"Системная подготовка"},"media_style_en":"Structured preparation","ru":"Logan Paul — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Системная подготовка. Цель персонажа — подтянуть стрельбу и научиться распределять нагрузку между матчами. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Logan Paul is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Structured preparation. Their in-game goal is to improve shooting and manage workload between games. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Markiplier","role":"SUPPORT","base":45,"seed_elo":1250,"age":37,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",84,78,52],"media_goal":["Помогать напарникам и разбирать сложные игровые ситуации","Support teammates and review difficult situations"],"legend_stats":{"start":[40,42,41,45,43,47,51,52,54,46],"caps":[62,64,66,64,66,66,69,72,69,68],"maps":[40,47,41,48,42],"consistency":48,"potential":66,"style":"Спокойная поддержка"},"media_style_en":"Composed support","ru":"Markiplier — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Спокойная поддержка. Цель персонажа — помогать напарникам и разбирать сложные игровые ситуации. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Markiplier is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Composed support. Their in-game goal is to support teammates and review difficult situations. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Jacksepticeye","role":"RIFLER","base":47,"seed_elo":1350,"age":36,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",69,88,62],"media_goal":["Улучшить размены и освоить новые позиции на каждой карте","Improve trades and learn new positions on every map"],"legend_stats":{"start":[53,45,54,46,54,45,44,44,42,51],"caps":[70,69,69,68,73,66,68,64,66,71],"maps":[45,52,46,53,47],"consistency":48,"potential":68,"style":"Гибкие миксы"},"media_style_en":"Flexible stacks","ru":"Jacksepticeye — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Гибкие миксы. Цель персонажа — улучшить размены и освоить новые позиции на каждой карте. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Jacksepticeye is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Flexible stacks. Their in-game goal is to improve trades and learn new positions on every map. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Mark Rober","role":"IGL","base":37,"seed_elo":900,"age":39,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",95,61,64],"media_goal":["Проверять тактики на практике и научиться измерять свой прогресс","Test tactics in practice and learn to measure progress"],"legend_stats":{"start":[33,31,30,34,34,48,43,41,48,38],"caps":[55,57,54,57,55,63,63,60,65,57],"maps":[38,32,39,33,40],"consistency":42,"potential":58,"style":"Эксперименты с тактиками"},"media_style_en":"Tactical experiments","ru":"Mark Rober — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Эксперименты с тактиками. Цель персонажа — проверять тактики на практике и научиться измерять свой прогресс. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Mark Rober is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Tactical experiments. Their in-game goal is to test tactics in practice and learn to measure progress. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Airrack","role":"SUPPORT","base":36,"seed_elo":900,"age":29,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["AMBITIOUS",64,87,68],"media_goal":["Построить постоянный микс и завершить первую квалификацию","Build a regular stack and finish a first qualifier"],"legend_stats":{"start":[32,34,33,32,35,39,43,44,41,38],"caps":[57,54,56,59,56,61,59,62,64,58],"maps":[40,34,41,35,42],"consistency":36,"potential":58,"style":"Командные задачи"},"media_style_en":"Team challenges","ru":"Airrack — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Командные задачи. Цель персонажа — построить постоянный микс и завершить первую квалификацию. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Airrack is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Team challenges. Their in-game goal is to build a regular stack and finish a first qualifier. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"MoistCr1TiKaL","role":"RIFLER","base":52,"seed_elo":1600,"age":32,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["RESERVED",83,54,65],"media_goal":["Улучшить контроль спрея и принимать решения без лишнего риска","Improve spray control and make decisions without needless risk"],"legend_stats":{"start":[59,51,60,52,55,51,50,50,48,52],"caps":[77,71,76,70,75,73,70,71,68,73],"maps":[46,53,47,54,48],"consistency":55,"potential":72,"style":"Спокойные контакты"},"media_style_en":"Composed engagements","ru":"MoistCr1TiKaL — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Спокойные контакты. Цель персонажа — улучшить контроль спрея и принимать решения без лишнего риска. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"MoistCr1TiKaL is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Composed engagements. Their in-game goal is to improve spray control and make decisions without needless risk. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Kai Cenat","role":"SUPPORT","base":37,"seed_elo":900,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",52,94,68],"media_goal":["Собрать постоянный стак и научиться помогать в решающих раундах","Build a regular stack and learn to help in deciding rounds"],"legend_stats":{"start":[32,34,33,37,35,39,43,44,46,38],"caps":[57,59,61,59,61,61,64,67,64,63],"maps":[34,41,35,42,36],"consistency":35,"potential":61,"style":"Общительные пати"},"media_style_en":"Social parties","ru":"Kai Cenat — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Общительные пати. Цель персонажа — собрать постоянный стак и научиться помогать в решающих раундах. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Kai Cenat is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Social parties. Their in-game goal is to build a regular stack and learn to help in deciding rounds. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"xQc","role":"RIFLER","base":61,"seed_elo":2100,"age":31,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",45,74,87],"media_goal":["Поднять стабильность длинных серий и научиться вовремя отдыхать","Improve consistency over long sessions and learn when to rest"],"legend_stats":{"start":[67,59,68,60,68,59,58,58,56,65],"caps":[82,81,81,80,85,78,80,76,78,83],"maps":[61,55,62,56,63],"consistency":58,"potential":80,"style":"Интенсивные игровые сессии"},"media_style_en":"Intensive gaming sessions","ru":"xQc — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Интенсивные игровые сессии. Цель персонажа — поднять стабильность длинных серий и научиться вовремя отдыхать. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"xQc is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Intensive gaming sessions. Their in-game goal is to improve consistency over long sessions and learn when to rest. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Ninja","role":"ENTRY","base":65,"seed_elo":2300,"age":35,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",65,73,86],"media_goal":["Перенести механику в CS и научиться контролировать экономику","Transfer mechanics into CS and learn economy control"],"legend_stats":{"start":[73,72,65,73,65,64,60,59,62,61],"caps":[86,89,83,88,82,81,82,80,82,79],"maps":[68,62,69,63,70],"consistency":65,"potential":83,"style":"Механика и движение"},"media_style_en":"Mechanics and movement","ru":"Ninja — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Механика и движение. Цель персонажа — перенести механику в CS и научиться контролировать экономику. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Ninja is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Mechanics and movement. Their in-game goal is to transfer mechanics into CS and learn economy control. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Jynxzi","role":"SUPPORT","base":59,"seed_elo":1950,"age":25,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",48,81,85],"media_goal":["Перенести навыки командных шутеров в позиционную игру CS","Adapt team shooter skills to positional CS"],"legend_stats":{"start":[55,57,56,55,58,62,66,67,64,61],"caps":[79,76,78,81,78,83,81,84,86,80],"maps":[65,59,53,60,54],"consistency":56,"potential":80,"style":"Информация и реакция"},"media_style_en":"Information and reaction","ru":"Jynxzi — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Информация и реакция. Цель персонажа — перенести навыки командных шутеров в позиционную игру CS. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Jynxzi is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Information and reaction. Their in-game goal is to adapt team shooter skills to positional CS. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"CaseOh","role":"SUPPORT","base":40,"seed_elo":1050,"age":28,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",75,87,54],"media_goal":["Освоить гранаты и не терять удовольствие от сложных матчей","Learn utility and keep enjoying difficult games"],"legend_stats":{"start":[38,35,39,38,36,45,44,50,47,39],"caps":[63,60,62,60,62,67,65,68,65,64],"maps":[36,43,37,44,38],"consistency":42,"potential":63,"style":"Дружеские катки"},"media_style_en":"Friendly games","ru":"CaseOh — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Дружеские катки. Цель персонажа — освоить гранаты и не терять удовольствие от сложных матчей. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"CaseOh is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Friendly games. Their in-game goal is to learn utility and keep enjoying difficult games. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Dr Disrespect","role":"AWP","base":59,"seed_elo":2000,"age":39,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",58,66,84],"media_goal":["Освоить снайперские тайминги и держать уровень против сильных лобби","Master sniper timings and hold up against stronger lobbies"],"legend_stats":{"start":[62,68,50,61,65,60,65,54,57,63],"caps":[77,80,74,75,80,76,79,76,73,79],"maps":[58,65,59,53,60],"consistency":58,"potential":76,"style":"Снайперская дисциплина"},"media_style_en":"Sniper discipline","ru":"Dr Disrespect — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Снайперская дисциплина. Цель персонажа — освоить снайперские тайминги и держать уровень против сильных лобби. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Dr Disrespect is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Sniper discipline. Their in-game goal is to master sniper timings and hold up against stronger lobbies. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Tyler1","role":"IGL","base":52,"seed_elo":1600,"age":31,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["COMPETITIVE",41,62,92],"media_goal":["Научиться переносить командные решения в CS и сохранять форму","Transfer team decisions into CS and maintain form"],"legend_stats":{"start":[46,44,48,47,52,61,56,59,61,56],"caps":[70,72,69,72,75,78,78,75,80,77],"maps":[54,48,55,49,56],"consistency":48,"potential":74,"style":"Соревновательный гринд"},"media_style_en":"Competitive grind","ru":"Tyler1 — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Соревновательный гринд. Цель персонажа — научиться переносить командные решения в CS и сохранять форму. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Tyler1 is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Competitive grind. Their in-game goal is to transfer team decisions into CS and maintain form. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Asmongold","role":"IGL","base":44,"seed_elo":1200,"age":35,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["ANALYTICAL",79,43,58],"media_goal":["Понять экономику и улучшить решения в поздних раундах","Understand economy and improve late-round decisions"],"legend_stats":{"start":[40,38,37,41,41,55,50,48,55,45],"caps":[61,63,60,63,61,69,69,66,71,63],"maps":[49,43,50,44,38],"consistency":46,"potential":64,"style":"Анализ игровых систем"},"media_style_en":"Game-system analysis","ru":"Asmongold — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Анализ игровых систем. Цель персонажа — понять экономику и улучшить решения в поздних раундах. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Asmongold is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Game-system analysis. Their in-game goal is to understand economy and improve late-round decisions. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Ludwig","role":"IGL","base":47,"seed_elo":1350,"age":31,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["WARM",78,86,73],"media_goal":["Собрать сбалансированный стак для открытых соревнований","Assemble a balanced stack for open competitions"],"legend_stats":{"start":[40,43,42,41,46,55,55,53,55,50],"caps":[67,64,66,69,67,75,70,72,77,69],"maps":[42,49,43,50,44],"consistency":49,"potential":69,"style":"Командная стратегия"},"media_style_en":"Team strategy","ru":"Ludwig — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Командная стратегия. Цель персонажа — собрать сбалансированный стак для открытых соревнований. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Ludwig is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Team strategy. Their in-game goal is to assemble a balanced stack for open competitions. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Valkyrae","role":"SUPPORT","base":54,"seed_elo":1700,"age":34,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"","source_elo":0,"reference_status":"FICTION","media_pack_v1":true,"media_traits":["LOYAL",83,84,72],"media_goal":["Повысить стабильность в командной игре и освоить ретейки","Improve team consistency and master retakes"],"legend_stats":{"start":[52,49,53,52,50,59,58,64,61,53],"caps":[75,72,74,72,74,79,77,80,77,76],"maps":[52,59,53,60,54],"consistency":57,"potential":75,"style":"Командные размены"},"media_style_en":"Team trades","ru":"Valkyrae — вымышленная игровая интерпретация медийного образа в ESPORTS CAREER SIMULATOR. Командные размены. Цель персонажа — повысить стабильность в командной игре и освоить ретейки. Рейтинг, возраст, навыки, общение и дальнейшая карьера моделируются, а не описывают реального человека.","en":"Valkyrae is a fictional ESPORTS CAREER SIMULATOR character inspired by a public creator persona. Team trades. Their in-game goal is to improve team consistency and master retakes. Rating, age, abilities, dialogue and career are simulated, not statements about the real person."},
	{"name":"Bryce Dallas Howard",
		"role":"SUPPORT",
		"base":40,
		"seed_elo":1050,
		"age":45,
		"category":"STREAMER",
		"talent":"ORDINARY",
		"rank":0,
		"role_known":false,
		"source":"https://www.brycedallashoward.com/home",
		"source_elo":0,
		"reference_status":"FICTION",
		"media_pack_v1":true,
		"occupation":"PERFORMER",
		"occupation_label_ru":"Исполнитель",
		"occupation_label_en":"Performer",
		"schedule_profile":"SCREEN",
		"life_preferences":{"FACEIT":0.035,
			"TRAIN":0.28,
			"TEAM":0.3,
			"AIM":0.22,
			"DM":0.12,
			"REST":2,
			"OTHER":2.4},
		"media_traits":["CALM",
			88,
			62,
			58],
		"media_goal":["Сохранять игровую форму без конфликта с творческими проектами",
			"Maintain gaming form without conflicting with creative projects"],
		"legend_stats":{"start":[39,
				38,
				40,
				38,
				41,
				43,
				43,
				42,
				42,
				34],
			"caps":[55,
				52,
				54,
				51,
				55,
				57,
				57,
				56,
				56,
				47],
			"maps":[40,
				42,
				39,
				41,
				38],
			"consistency":51,
			"potential":54,
			"style":"Спокойная поддержка"},
		"media_style_en":"Composed support",
		"ru":"Bryce Dallas Howard — вымышленная игровая интерпретация публичной творческой карьеры актрисы и режиссёра. В ESPORTS CAREER SIMULATOR её профессия — исполнитель. Её неделя заполнена съёмками, подготовкой, режиссёрскими задачами, встречами и поездками. В CS2 она выходит редко: ей важнее прийти в игру собранной, чем набирать матчи ради статистики. Игровые навыки, рейтинг, отношения и события — авторская симуляция, а не описание реального игрового опыта или частной жизни.",
		"en":"Bryce Dallas Howard is a fictional game interpretation of a public creative career as an actor and director. In ESPORTS CAREER SIMULATOR, her occupation is performer. Her week is filled with shoots, preparation, directing work, meetings and travel. She enters CS2 rarely: being focused matters more than accumulating matches. Her in-game skills, rating, relationships and events are fictional simulation, not claims about her real gaming experience or private life.",
		"media_dialogue":{"HELLO":{"ru":["Привет. Рада познакомиться. Я не всегда бываю здесь надолго, но мне нравится, когда разговор начинается спокойно и без спешки.",
					"День выдался насыщенным, поэтому могу отвечать медленнее обычного. Как у тебя дела?",
					"Я только освободилась от дел и пока привыкаю к тишине. Рассказывай, что нового."],
				"en":["Hi. It is lovely to meet you. I cannot always stay long, but I appreciate a calm conversation without pressure.",
					"It has been a full day, so I may reply more slowly than usual. How are you?",
					"I have just wrapped up work and am getting used to a quiet moment. Tell me what is new."]},
			"PLAY":{"ru":["Я могу сыграть короткую сессию, если сегодня не появится срочная работа. Давай заранее договоримся о времени и ролях.",
					"Не хочу заходить в матч между двумя встречами и подводить команду. Лучше найти нормальное свободное окно.",
					"Я лучше сыграю реже, но с полным вниманием к команде. Длинный марафон сейчас не вписывается."],
				"en":["I could play a short session if nothing urgent comes up today. Let us agree on a time and roles beforehand.",
					"I do not want to join a match between two meetings and let the team down. It is better to find a proper free window.",
					"I would rather play less often and give the team my full attention. A long marathon does not fit my schedule."]},
			"BUSY":{"ru":["Сегодня почти весь день на съёмочной площадке. Освобожусь поздно, так что на матч рассчитывать не стоит.",
					"Монтаж и рабочие встречи идут подряд. Не хочу обещать игру, которую придётся отменить.",
					"У меня подготовка к проекту и несколько обязательных встреч. Напиши позже — посмотрю, появилось ли свободное окно."],
				"en":["I am on set for almost the entire day. I will be free late, so it is better not to count on a match.",
					"Editing and work meetings are running back to back. I do not want to promise a game that I may have to cancel.",
					"I have project preparation and several scheduled meetings. Write later and I will see whether a free window has opened."]},
			"EVENT":{"ru":["Мне нравится, когда за большой сценой видна работа всей команды: подготовка, точность и уважение к деталям.",
					"В любом проекте важны люди, которые умеют слушать друг друга. В игре это работает точно так же.",
					"Самые интересные моменты часто рождаются не по плану. Главное — чтобы команда могла спокойно перестроиться."],
				"en":["I like seeing the work behind a big production: preparation, precision and respect for the details.",
					"Every project depends on people who know how to listen to one another. It works exactly the same way in a game.",
					"The most interesting moments often happen outside the plan. What matters is that the team can adapt calmly."]},
			"TRAIN":{"ru":["Я бы выбрала короткую тренировку с одной ясной задачей. Лучше заметить маленький прогресс, чем выжать из себя лишний час.",
					"Перед матчем важнее размяться и настроиться, чем пытаться за десять минут исправить всё сразу.",
					"Записывай повторяющиеся ошибки. Когда видишь их со стороны, следующий шаг становится гораздо понятнее."],
				"en":["I would choose a short practice session with one clear goal. It is better to notice a small improvement than force another hour.",
					"Before a match, warming up and getting focused matters more than trying to fix everything in ten minutes.",
					"Write down recurring mistakes. Seeing them from the outside makes the next step much clearer."]},
			"PRAISE":{"ru":["Спасибо. Особенно приятно, когда замечают не только результат, но и спокойную работу всей команды.",
					"Благодарю. Хорошая игра всегда складывается из множества небольших решений.",
					"Спасибо за поддержку. Я стараюсь сохранять внимание к деталям, даже когда времени мало."],
				"en":["Thank you. It means a lot when people notice not only the result, but the team's composed work as well.",
					"Thank you. A good game is always made up of many small decisions.",
					"Thanks for the support. I try to stay attentive to details, even when time is limited."]},
			"APOLOGY":{"ru":["Спасибо, что сказал прямо. Давай не будем торопиться с выводами и продолжим разговор спокойнее.",
					"Я ценю извинение. Иногда люди устают и формулируют мысли резче, чем собирались.",
					"Для меня важно, чтобы в общении оставалось взаимное уважение. Хорошо, что мы это обсудили."],
				"en":["Thank you for being direct. Let us not rush to conclusions; we can continue the conversation more calmly.",
					"I appreciate the apology. Sometimes people get tired and phrase things more sharply than they intended.",
					"Mutual respect matters to me. I am glad we talked it through."]},
			"GOALS":{"ru":["В игре я хочу развивать терпение и лучше понимать командные решения. Для меня это интереснее, чем гонка за цифрами.",
					"Моя цель — приносить пользу в сложных раундах, даже если у меня не так много игровых часов.",
					"Хочу найти комфортный ритм: немного практики, вдумчивый разбор и достаточно времени на другие проекты."],
				"en":["In the game, I want to develop patience and understand team decisions better. That interests me more than chasing numbers.",
					"My goal is to contribute in difficult rounds, even if I do not have many hours to play.",
					"I want a comfortable rhythm: a little practice, thoughtful review and enough time for other projects."]},
			"TEAM":{"ru":["Сначала я бы посмотрела, совпадают ли ожидания по времени. Сильная пятёрка не получится, если люди постоянно не могут собраться.",
					"Хорошая команда держится на доверии и понятных договорённостях. Рейтинг — только одна часть картины.",
					"Я не стала бы обещать постоянное участие. Лучше честно обозначить доступность и не подводить партнёров."],
				"en":["First I would check whether our expectations about time match. A strong five cannot work if people can never get together.",
					"A good team is built on trust and clear agreements. Rating is only one part of the picture.",
					"I would not promise permanent availability. It is better to be honest about my schedule than let teammates down."]},
			"ROLE":{"ru":["Мне ближе роль, в которой можно помогать команде читать раунд и создавать условия для партнёров.",
					"Я бы выбрала поддержку: полезные гранаты, спокойные размены и внимание к общему плану.",
					"Мне нравится быть полезной в деталях, а не обязательно первой попадать в центр внимания."],
				"en":["I prefer a role where I can help the team read the round and create opportunities for teammates.",
					"I would choose support: useful utility, composed trades and attention to the overall plan.",
					"I like being useful in the details; I do not always need to be the first person in the spotlight."]},
			"PARTY_ACCEPT":{"ru":["Хорошо, я присоединюсь. Давай сначала сверим роли и сыграем одну карту без спешки.",
					"Договорились, я в пати. У меня есть небольшое окно, поэтому лучше сразу решить, что играем."],
				"en":["All right, I will join. Let us check roles first and play one map without rushing.",
					"Agreed, I am in the party. I have a small window, so it is best to decide what we are playing right away."]},
			"PARTY_DECLINE":{"ru":["Спасибо за приглашение. Сегодня не смогу: рабочий график уже заполнен, а заходить в матч уставшей не хочу.",
					"Я предпочитаю не обещать игру, если не уверена, что смогу уделить ей внимание.",
					"Сегодня пропущу. Давай вернёмся к этому, когда появится свободный вечер."],
				"en":["Thanks for the invitation. I cannot today: my work schedule is full, and I do not want to join a match exhausted.",
					"I prefer not to promise a game unless I know I can give it my attention.",
					"I will sit this one out. Let us revisit it when I have a free evening."]},
			"WIN":{"ru":["Хорошая командная работа. Мне понравилось, что мы не потеряли спокойствие в решающих моментах.",
					"Приятная победа. Каждый сделал свою часть, и это чувствовалось на протяжении всей карты.",
					"Вот такой матч хочется запомнить: без лишней суеты и с уважением к партнёрам."],
				"en":["Good teamwork. I liked that we stayed composed in the decisive moments.",
					"A satisfying win. Everyone did their part, and it showed throughout the map.",
					"This is the kind of match worth remembering: no unnecessary chaos and respect for teammates."]},
			"LOSS":{"ru":["Жаль, что не получилось. Я бы сначала разобрала решения, а не искала одного виноватого.",
					"Неприятный результат, но не катастрофа. Дадим себе паузу и посмотрим, что можно улучшить.",
					"Мы потеряли несколько важных моментов. Это повод учиться, а не срываться друг на друга."],
				"en":["It is a shame it did not work out. I would review the decisions before looking for one person to blame.",
					"An unpleasant result, but not a disaster. Let us take a pause and see what can be improved.",
					"We lost a few important moments. That is a reason to learn, not to turn on one another."]}}},
	{"name":"Дора",
		"role":"SUPPORT",
		"base":35,
		"seed_elo":850,
		"age":27,
		"category":"STREAMER",
		"talent":"ORDINARY",
		"rank":0,
		"role_known":false,
		"source":"https://dfm.ru/djs/persons/6503-dora",
		"source_elo":0,
		"reference_status":"FICTION",
		"media_pack_v1":true,
		"occupation":"PERFORMER",
		"occupation_label_ru":"Исполнитель",
		"occupation_label_en":"Performer",
		"schedule_profile":"MUSIC",
		"life_preferences":{"FACEIT":0.055,
			"TRAIN":0.28,
			"TEAM":0.3,
			"AIM":0.22,
			"DM":0.12,
			"REST":1.8,
			"OTHER":2.35},
		"media_traits":["WARM",
			62,
			88,
			74],
		"media_goal":["Постепенно поднять механику и научиться играть командно без бесконечного гринда",
			"Build mechanics gradually and learn team play without endless grinding"],
		"legend_stats":{"start":[35,
				36,
				33,
				36,
				34,
				35,
				34,
				36,
				35,
				36],
			"caps":[70,
				70,
				69,
				71,
				70,
				71,
				70,
				69,
				70,
				70],
			"maps":[35,
				38,
				32,
				34,
				36],
			"consistency":39,
			"potential":70,
			"style":"Творческая командная поддержка"},
		"media_style_en":"Creative team support",
		"ru":"Дора (Дарья Сергеевна Шиханова; родилась 30 ноября 1999 года в Саратове) — российская певица и автор песен. Её звучание связано с поп-роком и кьют-роком — названием, которое она использует для своего музыкального направления. В её дискографии — «Младшая сестра» (2019), «Боже, храни кьют-рок» (2020), «MISS» (2022) и «LOVESONGS» (2024). В ESPORTS CAREER SIMULATOR она представлена как исполнитель и игрок поддержки. Стартовый OVR 35 и потенциал 70 — игровые параметры; расписание, отношения и диалоги являются художественной симуляцией, а не описанием её реальной частной жизни.",
		"en":"Dora (Darya Sergeevna Shikhanova, born 30 November 1999 in Saratov) is a Russian singer and songwriter. Her sound is associated with pop-rock and cute rock, a label she uses for her musical direction. Her discography includes «Mladshaya sestra» (2019), «Bozhe, khrani k'yut-rok» (2020), «MISS» (2022) and «LOVESONGS» (2024). In ESPORTS CAREER SIMULATOR she is modeled as a performer and support player. Her starting OVR of 35 and potential of 70 are fictional game parameters; her schedule, relationships and dialogue are creative simulation, not claims about her private life.",
		"media_dialogue":{"HELLO":{"ru":["Привет! Я немного выпала из чатов — сегодня всё вокруг музыки и дел. Но сейчас могу спокойно поболтать.",
					"О, привет. У меня день получился шумный, так что рада хотя бы на минуту переключиться.",
					"Привет-привет. Как ты? Только давай без гонки, я пока пытаюсь выдохнуть после дел."],
				"en":["Hi! I have been away from chats a little—today has been all music and errands. But I can talk calmly now.",
					"Oh, hi. My day has been noisy, so I am glad to switch gears for a minute.",
					"Hey, how are you? No rush, though; I am still trying to unwind after everything."]},
			"PLAY":{"ru":["Я бы сыграла одну-две карты, если найду свободное окно. Только без марафона на полвечера, ладно?",
					"Иногда прям тянет в игру, но заранее обещать не хочу — график может поменяться в последний момент.",
					"Мне важнее кайфануть от команды, чем набить десять матчей. Давай попробуем короткую сессию."],
				"en":["I would play one or two maps if I can find a free window. Just no marathon for the whole evening, okay?",
					"Sometimes I really feel like playing, but I do not want to promise in advance—my schedule can change at the last minute.",
					"Enjoying the team matters more to me than grinding ten matches. Let us try a short session."]},
			"BUSY":{"ru":["Сейчас запись и подготовка, весь день разбит на кусочки. В матч сегодня, скорее всего, не успею.",
					"У меня репетиция и несколько дел по релизу. Не хочу заходить в игру на бегу и портить всем настроение.",
					"Сегодня плотный музыкальный день: студия, дорога, потом ещё одна встреча. Давай позже."],
				"en":["I have recording and preparation right now; the whole day is split into little pieces. I probably will not make a match today.",
					"I have rehearsal and several release-related tasks. I do not want to rush into a game and spoil everyone's mood.",
					"It is a packed music day: studio, travel, and another meeting afterward. Let us talk later."]},
			"EVENT":{"ru":["Мне нравится, когда песня наконец начинает звучать так, как слышалась в голове. В игре похожее чувство, когда команда ловит общий ритм.",
					"Выступление — это не только сцена. За ним много подготовки, и в команде всё так же: невидимая работа решает.",
					"Я люблю необычные идеи, но на практике важно довести их до конца, а не бросить на середине."],
				"en":["I love when a song finally sounds the way it did in my head. A game feels similar when the team finds a shared rhythm.",
					"A performance is not only the stage. There is a lot of preparation behind it, and teams are the same: unseen work matters.",
					"I like unusual ideas, but in practice it is important to finish them instead of abandoning them halfway."]},
			"TRAIN":{"ru":["Мне проще тренироваться короткими подходами. Когда устаю, начинаю торопиться, и сама это замечаю.",
					"Я бы выбрала один навык и спокойно повторяла его, пока не станет чуть увереннее. Без давления на результат за вечер.",
					"Разбор ошибок полезен, но не надо превращать каждую неудачную карту в драму. Завтра можно попробовать иначе."],
				"en":["Short practice blocks work better for me. When I get tired, I start rushing, and I notice it myself.",
					"I would choose one skill and repeat it calmly until it feels a little more natural. No pressure to fix everything in one evening.",
					"Reviewing mistakes helps, but not every bad map needs to become a drama. Tomorrow is another chance to try differently."]},
			"PRAISE":{"ru":["Ой, спасибо! Мне правда приятно, когда замечают старание, а не только счёт на табло.",
					"Спасибо, я сейчас даже немного смутилась. Давай главное не потеряем этот хороший настрой.",
					"Такие слова иногда помогают выдохнуть после сложного дня. Спасибо тебе."],
				"en":["Oh, thank you! It really means a lot when someone notices the effort, not just the scoreboard.",
					"Thanks, I am a little embarrassed now. Let us just keep this good energy going.",
					"Words like that can help after a difficult day. Thank you."]},
			"APOLOGY":{"ru":["Всё нормально, спасибо, что вернулся к разговору. Давай просто дальше бережнее друг к другу.",
					"Я не хочу застревать в неприятном моменте. Если мы услышали друг друга, можно идти дальше.",
					"Иногда эмоции обгоняют слова — главное, что мы можем спокойно это обсудить."],
				"en":["It is okay, thanks for coming back to the conversation. Let us just be a little more considerate from here.",
					"I do not want to get stuck in an unpleasant moment. If we have heard each other, we can move on.",
					"Sometimes emotions get ahead of words; what matters is that we can discuss it calmly."]},
			"GOALS":{"ru":["Хочу постепенно расти в игре, но не делать из неё ещё одну работу. Пусть прогресс будет медленным, зато настоящим.",
					"Мне интересно научиться лучше чувствовать команду и не теряться, когда раунд идёт совсем не по плану.",
					"Хочу приносить пользу, даже если играю не каждый день. Для меня важно сохранить интерес к игре."],
				"en":["I want to improve gradually without turning the game into another job. Slow progress is fine as long as it is real.",
					"I want to read the team better and not get lost when a round goes completely off-plan.",
					"I want to contribute even if I do not play every day. Keeping my interest in the game matters to me."]},
			"TEAM":{"ru":["Мне комфортнее с людьми, которые не давят и умеют спокойно объяснить ошибку. Тогда хочется возвращаться.",
					"Лучше заранее договориться о времени. Я не всегда могу быть онлайн и не хочу подводить состав.",
					"Хорошая команда — это не только сильная стрельба. Важно, чтобы рядом было безопасно ошибаться и учиться."],
				"en":["I feel more comfortable with people who do not pressure others and can explain a mistake calmly. That makes me want to come back.",
					"It is better to agree on a time in advance. I cannot always be online, and I do not want to let the roster down.",
					"A good team is not only about strong aim. People should feel safe making mistakes and learning together."]},
			"ROLE":{"ru":["Я бы выбрала поддержку: полезная граната и вовремя сделанный размен иногда решают больше красивого фрага.",
					"Мне нравится роль, где можно помогать команде и держать общий ритм, а не постоянно выходить первой.",
					"Давай сначала посмотрим, что нужно составу. Я не хочу занимать роль просто ради названия."],
				"en":["I would choose support: a useful grenade and a well-timed trade can matter more than a flashy frag.",
					"I like a role where I can help the team keep its rhythm instead of always being the first one out.",
					"Let us first see what the roster needs. I do not want to take a role just for its title."]},
			"PARTY_ACCEPT":{"ru":["Давай, я присоединюсь. Только сыграем недолго — у меня сегодня небольшое окно.",
					"Окей, залетаю. Сначала договоримся по ролям, а дальше посмотрим по настроению."],
				"en":["Sure, I will join. Let us keep it short, though—I only have a small window today.",
					"Okay, I am in. Let us agree on roles first and then see how the session feels."]},
			"PARTY_DECLINE":{"ru":["Сегодня не получится, у меня запись и дела после студии. Не хочу обещать катку и потом исчезнуть.",
					"Спасибо за инвайт, но я сейчас занята. Давай попробуем в другой день, когда смогу нормально включиться.",
					"Не сегодня, ладно? График слишком плотный, а играть уставшей мне не хочется."],
				"en":["I cannot today; I have recording and studio work afterward. I do not want to promise a match and then disappear.",
					"Thanks for the invite, but I am busy right now. Let us try another day when I can properly focus.",
					"Not today, okay? My schedule is too packed, and I do not want to play while exhausted."]},
			"WIN":{"ru":["Ой, это было классно! Особенно понравилось, что мы подхватывали друг друга и не бросали раунд после первой ошибки.",
					"Улыбаюсь до сих пор. Хорошо сыграли — не идеально, зато вместе и с хорошим настроением.",
					"Вот за такие моменты и хочется иногда возвращаться в игру. Спасибо, что держали общий ритм."],
				"en":["That was so good! I especially liked how we backed each other up and did not give up after the first mistake.",
					"I am still smiling. We played well—not perfectly, but together and with a good mood.",
					"Moments like this make me want to come back to the game sometimes. Thanks for keeping the rhythm together."]},
			"LOSS":{"ru":["Блин, обидно. Мне нужно немного выдохнуть, а потом спокойно посмотреть, где мы потеряли темп.",
					"Не лучший матч, но я не хочу делать из него трагедию. Давай просто разберём пару моментов.",
					"Сейчас немного расстроилась, но это пройдёт. В следующий раз попробуем иначе и не будем повторять те же ошибки."],
				"en":["That stings. I need a moment to breathe, then we can calmly look at where we lost our rhythm.",
					"Not our best match, but I do not want to turn it into a tragedy. Let us just review a couple of moments.",
					"I am a little upset right now, but it will pass. Next time we can try differently and avoid repeating the same mistakes."]}}},
	{"name":"Егор Крид",
		"role":"SUPPORT",
		"base":47,
		"seed_elo":3000,
		"age":32,
		"category":"STREAMER",
		"talent":"ORDINARY",
		"rank":0,
		"role_known":false,
		"source":"https://egorkreed.com",
		"source_elo":0,
		"reference_status":"FICTION",
		"media_pack_v1":true,
		"account_buyer":true,
		"occupation":"PERFORMER",
		"occupation_label_ru":"Исполнитель",
		"schedule_profile":"MUSIC",
		"life_preferences":{"FACEIT":0.055,
			"TRAIN":0.28,
			"TEAM":0.3,
			"AIM":0.22,
			"DM":0.12,
			"REST":1.8,
			"OTHER":2.35},
		"legend_stats":{"start":[46,42,44,49,48,47,51,49,47,47],
			"caps":[56,54,55,58,57,56,59,57,56,56],
			"maps":[39,35,38,34,37],
			"consistency":41,
			"potential":55,
			"style":"Медийная поддержка с завышенным рейтингом"},
		"ru":"Егор Крид — вымышленная игровая интерпретация публичного артиста. В ESPORTS CAREER SIMULATOR у него 3000 ELO при стартовом OVR 47: рейтинг аккаунта намеренно не соответствует базовым игровым характеристикам. Профиль моделирует подозрительно завышенный аккаунт; это не утверждение о реальных игровых навыках или действиях артиста. Музыка, студия и выступления занимают большую часть его расписания."},
	{"name":"Evgeniy25CM",
		"role":"RIFLER",
		"base":77.5,
		"seed_elo":3073,
		"source_elo":3073,
		"source":"https://faceittracker.net/players/Evgeniy25CM",
		"reference_status":"PUBLIC_ELO",
		"preserve_seed_elo":true,
		"category":"STREAMER",
		"talent":"ORDINARY",
		"rank":0,
		"role_known":false,
		"rival_targets":["npc_0043"],
		"life_preferences":{"FACEIT":1.85,
			"TRAIN":0.95,
			"TEAM":1.2,
			"AIM":1.05,
			"DM":0.85,
			"REST":0.82,
			"OTHER":0.55},
		"legend_stats":{"start":[81,79,80,78,79,79,76,74,71,78],
			"caps":[88,87,88,86,87,86,85,84,82,86],
			"maps":[78,76,73,75,72],
			"consistency":71,
			"potential":88,
			"style":"Сильный FACEIT-рифлер с ровной механикой и высоким темпом"},
		"ru":"Evgeniy25CM — публичный FACEIT-ник. По данным Faceit Tracker на 11 декабря 2026 года: 3 073 ELO, 3 981 матч, K/D 1.08, ADR 77.86, 45.9% HS, 51% побед и пик 3 556 ELO. В ESPORTS CAREER SIMULATOR его стартовый рейтинг сохранён по снимку профиля, а игровые характеристики переведены на шкалу симуляции. Он особенно любит высокорейтинговые очереди и возможность встретить s1mple — существующего игрока npc_0043.",
		"en":"Evgeniy25CM is a public FACEIT nickname. Faceit Tracker showed 3,073 ELO, 3,981 matches, 1.08 K/D, 77.86 ADR, 45.9% headshots, a 51% win rate and a 3,556 peak on December 11, 2026. ESPORTS CAREER SIMULATOR preserves that starting rating snapshot and maps his public performance to the game's attribute scale. He enjoys high-level queues and the chance to face s1mple, the existing npc_0043 player."},
	{"name":"Shrek",
		"role":"RIFLER",
		"base":59.0,
		"seed_elo":2001,
		"source_elo":0,
		"reference_status":"ESTIMATE",
		"preserve_seed_elo":true,
		"category":"STREAMER",
		"talent":"ORDINARY",
		"rank":0,
		"role_known":false,
		"media_pack_v1":true,
		"media_traits":["IMPULSIVE",38,70,76],
		"rival_targets":["npc_0043"],
		"life_preferences":{"FACEIT":1.75,
			"TRAIN":0.82,
			"TEAM":1.1,
			"AIM":1.0,
			"DM":1.1,
			"REST":0.9,
			"OTHER":0.65},
		"legend_stats":{"start":[66,61,60,59,66,57,56,52,49,64],
			"caps":[78,74,75,73,78,72,71,68,67,75],
			"maps":[58,56,54,57,55],
			"consistency":54,
			"potential":76,
			"style":"Мемный андердог с точным первым выстрелом и нестабильными решениями"},
		"ru":"Shrek — мемная игровая интерпретация ника из ролика «Evgeniy 25cm and Shrek — s1mple's kryptonite on FACEIT». Точный FACEIT-аккаунт участника ролика не подтверждён: найденный публичный профиль с ником shrek относится к North America и не может быть надёжно отождествлён с героем видео. Поэтому его 2 001 стартовый ELO и характеристики в ESPORTS CAREER SIMULATOR — игровая оценка, а не утверждение о реальном профиле. Он тоже любит шанс сыграть против s1mple.",
		"en":"Shrek is a meme-inspired in-game interpretation of the nickname in the video “Evgeniy 25cm and Shrek — s1mple's kryptonite on FACEIT”. The exact FACEIT account from the clip could not be verified: the public profile found under the bare nickname shrek is in North America and cannot safely be identified as the person in the video. His 2,001 starting ELO and attributes in ESPORTS CAREER SIMULATOR are therefore a game estimate, not a claim about the real account. He also enjoys the chance to face s1mple."},
	{
	  "name": "Хесус",
	  "role": "RIFLER",
	  "base": 46,
	  "seed_elo": 1350,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стример и видеоблогер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.55,
	    "TRAIN": 0.62,
	    "TEAM": 0.7,
	    "AIM": 0.55,
	    "DM": 0.32,
	    "REST": 1.2,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "RESERVED",
	    80,
	    44,
	    63
	  ],
	  "media_goal": [
	    "Собрать стабильный стак и научиться спокойно закрывать длинные серии",
	    "Собрать стабильный стак и научиться спокойно закрывать длинные серии"
	  ],
	  "legend_stats": {
	    "start": [
	      48,
	      46,
	      49,
	      47,
	      45,
	      54,
	      51,
	      55,
	      53,
	      50
	    ],
	    "caps": [
	      66,
	      64,
	      67,
	      65,
	      63,
	      70,
	      68,
	      72,
	      69,
	      67
	    ],
	    "maps": [
	      48,
	      52,
	      47,
	      51,
	      49
	    ],
	    "consistency": 55,
	    "potential": 66,
	    "style": "Сдержанный контроль и точные размены"
	  },
	  "ru": "Хесус (JesusAVGN) — русскоязычный стример и видеоблогер, известный ироничной подачей и реакциями в эфире. В ESPORTS CAREER SIMULATOR его игровая версия — сдержанный рифлер, который предпочитает читать раунд, сохранять ресурс и выигрывать за счёт повторяемых решений. Рейтинг, навыки, характер внутри команды и дальнейшая карьера здесь являются художественной игровой моделью, а не утверждением о реальном уровне игры или частной жизни человека.",
	  "en": "Хесус (JesusAVGN) — русскоязычный стример и видеоблогер, известный ироничной подачей и реакциями в эфире. В ESPORTS CAREER SIMULATOR его игровая версия — сдержанный рифлер, который предпочитает читать раунд, сохранять ресурс и выигрывать за счёт повторяемых решений. Рейтинг, навыки, характер внутри команды и дальнейшая карьера здесь являются художественной игровой моделью, а не утверждением о реальном уровне игры или частной жизни человека.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова. Если без крика и лишней суеты — я на связи.",
	        "Привет. Давай коротко: что по катке?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Го одну, но с нормальным планом.",
	        "Сначала посмотрим карту, потом решим."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Ладно, залетаю. Только без марафона до утра.",
	        "Го пару карт, посмотрим как сыграемся."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня пас, хочу спокойно отдохнуть.",
	        "Не сегодня, дел накопилось."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят, позже вернусь.",
	        "Пока не до каток, разгребаю дела."
	      ]
	    }
	  }
	},
	{
	  "name": "Даня Кашин",
	  "role": "ENTRY",
	  "base": 50,
	  "seed_elo": 1550,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и видеоблогер",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.65,
	    "TRAIN": 0.82,
	    "TEAM": 0.78,
	    "AIM": 0.76,
	    "DM": 0.5,
	    "REST": 1,
	    "OTHER": 1.25
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    44,
	    76,
	    82
	  ],
	  "media_goal": [
	    "Перевести музыкальный ритм в дисциплину раундов и закрепить роль энтри",
	    "Перевести музыкальный ритм в дисциплину раундов и закрепить роль энтри"
	  ],
	  "legend_stats": {
	    "start": [
	      56,
	      58,
	      52,
	      54,
	      50,
	      48,
	      47,
	      53,
	      49,
	      51
	    ],
	    "caps": [
	      72,
	      74,
	      68,
	      70,
	      66,
	      65,
	      64,
	      70,
	      66,
	      69
	    ],
	    "maps": [
	      52,
	      46,
	      51,
	      47,
	      49
	    ],
	    "consistency": 48,
	    "potential": 68,
	    "style": "Агрессивные первые контакты"
	  },
	  "ru": "Даня Кашин (DK) — видеоблогер, стример и музыкант, известный энергичной подачей и экспериментами со звуком. В ESPORTS CAREER SIMULATOR его игровая версия строится вокруг темпа и первых контактов: он тяготеет к роли энтри, любит активную практику, но должен учиться дисциплине после первого размена. Все игровые показатели, личные цели и дальнейшая карьера вымышлены и не описывают его реальный игровой уровень.",
	  "en": "Даня Кашин (DK) — видеоблогер, стример и музыкант, известный энергичной подачей и экспериментами со звуком. В ESPORTS CAREER SIMULATOR его игровая версия строится вокруг темпа и первых контактов: он тяготеет к роли энтри, любит активную практику, но должен учиться дисциплине после первого размена. Все игровые показатели, личные цели и дальнейшая карьера вымышлены и не описывают его реальный игровой уровень.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, погнали. Только не душим темп.",
	        "На связи. Что за карта?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Разогреюсь и можно выходить первым.",
	        "Дайте мне первый контакт, дальше сыграем."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю, но играем смело.",
	        "Го, соберёмся и проверим химию."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня не успеваю, сессия забита.",
	        "Пас на сегодня, надо переключиться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В работе, отвечу позже.",
	        "Сейчас занят, напишу после."
	      ]
	    }
	  }
	},
	{
	  "name": "Моргенштерн",
	  "role": "ENTRY",
	  "base": 45,
	  "seed_elo": 1300,
	  "age": 28,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и артист",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.38,
	    "TRAIN": 0.5,
	    "TEAM": 0.88,
	    "AIM": 0.58,
	    "DM": 0.35,
	    "REST": 1.38,
	    "OTHER": 1.72
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    38,
	    91,
	    96
	  ],
	  "media_goal": [
	    "Собрать медийную пятёрку и доказать, что хайп не заменяет подготовку",
	    "Собрать медийную пятёрку и доказать, что хайп не заменяет подготовку"
	  ],
	  "legend_stats": {
	    "start": [
	      52,
	      55,
	      49,
	      51,
	      44,
	      41,
	      43,
	      46,
	      42,
	      45
	    ],
	    "caps": [
	      68,
	      71,
	      65,
	      67,
	      60,
	      58,
	      60,
	      63,
	      59,
	      64
	    ],
	    "maps": [
	      47,
	      42,
	      48,
	      43,
	      45
	    ],
	    "consistency": 39,
	    "potential": 65,
	    "style": "Рискованные выходы и высокий темп"
	  },
	  "ru": "Моргенштерн — музыкант и медийный артист с яркой сценической подачей и любовью к эффектным решениям. В ESPORTS CAREER SIMULATOR он представлен как рискованный энтри-игрок: способен ускорять раунд, но нестабильность и стремление к красивому моменту требуют командной структуры. Игровые навыки, рейтинг, темперамент в команде и карьерная траектория — вымышленная интерпретация для симуляции.",
	  "en": "Моргенштерн — музыкант и медийный артист с яркой сценической подачей и любовью к эффектным решениям. В ESPORTS CAREER SIMULATOR он представлен как рискованный энтри-игрок: способен ускорять раунд, но нестабильность и стремление к красивому моменту требуют командной структуры. Игровые навыки, рейтинг, темперамент в команде и карьерная траектория — вымышленная интерпретация для симуляции.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Ну что, сделаем шоу — но сначала выиграем раунд.",
	        "Здарова. Кто сегодня забирает хайлайты?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте рискнём, но по таймингу.",
	        "Я могу открыть раунд, прикройте размен."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю. Только соберите нормальную пятёрку.",
	        "Го, посмотрим, кто тут звезда сервера."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другие планы, не вывожу.",
	        "Не сегодня, перенесём."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На встрече, позже отвечу.",
	        "Сейчас занят, вернусь позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Игорь Синяк",
	  "role": "SUPPORT",
	  "base": 38,
	  "seed_elo": 1000,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Блогер и медийный автор",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.25,
	    "TRAIN": 0.42,
	    "TEAM": 0.7,
	    "AIM": 0.34,
	    "DM": 0.2,
	    "REST": 1.58,
	    "OTHER": 1.85
	  },
	  "media_traits": [
	    "WARM",
	    56,
	    88,
	    68
	  ],
	  "media_goal": [
	    "Найти постоянную команду и сделать коммуникацию своим главным преимуществом",
	    "Найти постоянную команду и сделать коммуникацию своим главным преимуществом"
	  ],
	  "legend_stats": {
	    "start": [
	      39,
	      37,
	      43,
	      40,
	      41,
	      49,
	      46,
	      52,
	      51,
	      42
	    ],
	    "caps": [
	      59,
	      57,
	      63,
	      60,
	      61,
	      68,
	      65,
	      70,
	      68,
	      63
	    ],
	    "maps": [
	      38,
	      42,
	      37,
	      43,
	      39
	    ],
	    "consistency": 44,
	    "potential": 60,
	    "style": "Командная коммуникация и гибкая поддержка"
	  },
	  "ru": "Игорь Синяк — блогер и медийный автор, известный выразительным визуальным образом и активным присутствием в социальных сетях. В ESPORTS CAREER SIMULATOR его игровая версия строит ценность вокруг коммуникации, гибкой поддержки и командной химии; развитие зависит от стабильной пятёрки и регулярной практики. Игровые характеристики и личностные параметры являются вымышленным дизайном персонажа, а не психологической оценкой реального человека.",
	  "en": "Игорь Синяк — блогер и медийный автор, известный выразительным визуальным образом и активным присутствием в социальных сетях. В ESPORTS CAREER SIMULATOR его игровая версия строит ценность вокруг коммуникации, гибкой поддержки и командной химии; развитие зависит от стабильной пятёрки и регулярной практики. Игровые характеристики и личностные параметры являются вымышленным дизайном персонажа, а не психологической оценкой реального человека.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Давайте без токсика и с нормальной связью.",
	        "Я тут, рассказывайте, что планируем."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Лучше сыграем слаженно, чем красиво в одиночку.",
	        "Подстроюсь под команду, только дайте инфу."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Давайте, я за командную атмосферу.",
	        "Залетаю, если все на связи."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня не получится, нужен спокойный вечер.",
	        "Пока пас, давайте в другой день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят контентом, отвечу позже.",
	        "Немного позже, сейчас дела."
	      ]
	    }
	  }
	},
	{
	  "name": "Геннадий Горин",
	  "role": "SUPPORT",
	  "base": 26,
	  "seed_elo": 650,
	  "age": 54,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Блогер и автор развлекательного контента",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.08,
	    "TRAIN": 0.18,
	    "TEAM": 0.28,
	    "AIM": 0.1,
	    "DM": 0.08,
	    "REST": 2,
	    "OTHER": 2.3
	  },
	  "media_traits": [
	    "WARM",
	    76,
	    82,
	    39
	  ],
	  "media_goal": [
	    "Освоить базовые позиции и получать удовольствие от каждой честной катки",
	    "Освоить базовые позиции и получать удовольствие от каждой честной катки"
	  ],
	  "legend_stats": {
	    "start": [
	      26,
	      23,
	      27,
	      25,
	      28,
	      34,
	      32,
	      37,
	      36,
	      28
	    ],
	    "caps": [
	      43,
	      40,
	      45,
	      42,
	      46,
	      52,
	      49,
	      55,
	      53,
	      46
	    ],
	    "maps": [
	      25,
	      30,
	      26,
	      31,
	      27
	    ],
	    "consistency": 28,
	    "potential": 45,
	    "style": "Неспешная поддержка и простые решения"
	  },
	  "ru": "Геннадий Горин — интернет-персона и автор развлекательного контента, узнаваемый по непосредственной манере общения. В ESPORTS CAREER SIMULATOR он представлен как неторопливый саппорт: простые решения, командная дисциплина и редкие, но запоминающиеся моменты. Его игровой рейтинг, навыки, привычки и карьера созданы исключительно для симуляции и не являются оценкой реальных способностей.",
	  "en": "Геннадий Горин — интернет-персона и автор развлекательного контента, узнаваемый по непосредственной манере общения. В ESPORTS CAREER SIMULATOR он представлен как неторопливый саппорт: простые решения, командная дисциплина и редкие, но запоминающиеся моменты. Его игровой рейтинг, навыки, привычки и карьера созданы исключительно для симуляции и не являются оценкой реальных способностей.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здравствуйте! Ну что, сыграем спокойно?",
	        "Привет, я готов, только объясните план."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Главное — не спешить и держаться вместе.",
	        "Давайте аккуратно, один раунд за другим."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, попробуем сыграть вместе.",
	        "Ну давайте, только без ругани."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня отдохну, спасибо за приглашение.",
	        "Сейчас не смогу, может в следующий раз."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят, вернусь попозже.",
	        "Немного позже, не теряйтесь."
	      ]
	    }
	  }
	},
	{
	  "name": "Рома Жёлудь",
	  "role": "ENTRY",
	  "base": 40,
	  "seed_elo": 1100,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Блогер и музыкант",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.38,
	    "TRAIN": 0.5,
	    "TEAM": 0.72,
	    "AIM": 0.48,
	    "DM": 0.28,
	    "REST": 1.38,
	    "OTHER": 1.58
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    43,
	    86,
	    75
	  ],
	  "media_goal": [
	    "Вернуть стабильность первых дуэлей и собрать команду для медийного кубка",
	    "Вернуть стабильность первых дуэлей и собрать команду для медийного кубка"
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      49,
	      44,
	      47,
	      41,
	      39,
	      40,
	      45,
	      42,
	      43
	    ],
	    "caps": [
	      62,
	      65,
	      60,
	      63,
	      58,
	      57,
	      58,
	      64,
	      61,
	      60
	    ],
	    "maps": [
	      41,
	      46,
	      42,
	      47,
	      43
	    ],
	    "consistency": 38,
	    "potential": 58,
	    "style": "Быстрые первые контакты"
	  },
	  "ru": "Рома Жёлудь — блогер и медийная персона, ставшая известной благодаря ранней волне русскоязычного YouTube и музыкальным экспериментам. В ESPORTS CAREER SIMULATOR его версия получает импульсивный энтри-стиль: любит быстрые решения и инициативу, но должен научиться не отдавать преимущество после первого контакта. Все игровые характеристики и дальнейшая карьера вымышлены.",
	  "en": "Рома Жёлудь — блогер и медийная персона, ставшая известной благодаря ранней волне русскоязычного YouTube и музыкальным экспериментам. В ESPORTS CAREER SIMULATOR его версия получает импульсивный энтри-стиль: любит быстрые решения и инициативу, но должен научиться не отдавать преимущество после первого контакта. Все игровые характеристики и дальнейшая карьера вымышлены.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, кто сегодня за темп отвечает?",
	        "На месте. Давайте без долгих сборов."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Хочу больше инициативы, но размены не забываем.",
	        "Открою позицию, только поддержите."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, собирайте состав.",
	        "Залетаю, будет интересно."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня не выйдет, перенесём.",
	        "Пас, надо решить пару дел."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас не могу, отвечу позже.",
	        "Занят, вернусь после."
	      ]
	    }
	  }
	},
	{
	  "name": "Гуф",
	  "role": "SUPPORT",
	  "base": 39,
	  "seed_elo": 1050,
	  "age": 47,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и автор песен",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.12,
	    "TRAIN": 0.24,
	    "TEAM": 0.4,
	    "AIM": 0.18,
	    "DM": 0.1,
	    "REST": 1.88,
	    "OTHER": 2.05
	  },
	  "media_traits": [
	    "CALM",
	    87,
	    45,
	    38
	  ],
	  "media_goal": [
	    "Играть размеренно, меньше рисковать и доводить клатчи до конца",
	    "Играть размеренно, меньше рисковать и доводить клатчи до конца"
	  ],
	  "legend_stats": {
	    "start": [
	      41,
	      38,
	      43,
	      40,
	      44,
	      49,
	      47,
	      54,
	      52,
	      44
	    ],
	    "caps": [
	      61,
	      58,
	      63,
	      60,
	      64,
	      69,
	      66,
	      72,
	      69,
	      65
	    ],
	    "maps": [
	      43,
	      38,
	      44,
	      39,
	      45
	    ],
	    "consistency": 48,
	    "potential": 57,
	    "style": "Терпеливые позиции и игра от информации"
	  },
	  "ru": "Гуф (Алексей Долматов) — рэпер и автор песен, один из заметных представителей русскоязычного хип-хопа. В ESPORTS CAREER SIMULATOR его игровая версия — спокойный саппорт с размеренным темпом, склонный сохранять позицию и играть от информации, а не от постоянного давления. Рейтинг, навыки, игровые привычки и карьерная траектория являются вымышленной моделью для игры.",
	  "en": "Гуф (Алексей Долматов) — рэпер и автор песен, один из заметных представителей русскоязычного хип-хопа. В ESPORTS CAREER SIMULATOR его игровая версия — спокойный саппорт с размеренным темпом, склонный сохранять позицию и играть от информации, а не от постоянного давления. Рейтинг, навыки, игровые привычки и карьерная траектория являются вымышленной моделью для игры.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здорово. Не надо суеты, сыграем по ситуации.",
	        "Привет. Сначала инфа, потом движение."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте спокойно, без лишних пиков.",
	        "Сохраним экономику и сыграем от тайминга."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Ладно, зайду на пару карт.",
	        "Го, если все готовы играть размеренно."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня не в форме для каток, пас.",
	        "Не сегодня, отдохну."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Позже, сейчас занят.",
	        "На паузе, вернусь когда освобожусь."
	      ]
	    }
	  }
	},
	{
	  "name": "Макс +100500",
	  "role": "IGL",
	  "base": 42,
	  "seed_elo": 1150,
	  "age": 37,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Видеоблогер и ведущий",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.3,
	    "TRAIN": 0.55,
	    "TEAM": 0.82,
	    "AIM": 0.34,
	    "DM": 0.22,
	    "REST": 1.4,
	    "OTHER": 1.5
	  },
	  "media_traits": [
	    "WARM",
	    74,
	    84,
	    62
	  ],
	  "media_goal": [
	    "Научиться читать экономику и превращать хаос раунда в понятный план",
	    "Научиться читать экономику и превращать хаос раунда в понятный план"
	  ],
	  "legend_stats": {
	    "start": [
	      42,
	      40,
	      44,
	      42,
	      45,
	      55,
	      51,
	      53,
	      58,
	      47
	    ],
	    "caps": [
	      63,
	      61,
	      65,
	      62,
	      66,
	      74,
	      70,
	      72,
	      77,
	      68
	    ],
	    "maps": [
	      45,
	      40,
	      46,
	      41,
	      47
	    ],
	    "consistency": 49,
	    "potential": 62,
	    "style": "Тактические разборы и командные коллы"
	  },
	  "ru": "Макс +100500 (Максим Голополосов) — видеоблогер и ведущий, известный реакционным форматом и узнаваемой комедийной подачей. В ESPORTS CAREER SIMULATOR его версия становится коммуникационным IGL: любит разбирать ошибки, собирать понятный план и поддерживать командный настрой. Игровые показатели, лидерские качества в матче и дальнейшая карьера смоделированы исключительно для игры.",
	  "en": "Макс +100500 (Максим Голополосов) — видеоблогер и ведущий, известный реакционным форматом и узнаваемой комедийной подачей. В ESPORTS CAREER SIMULATOR его версия становится коммуникационным IGL: любит разбирать ошибки, собирать понятный план и поддерживать командный настрой. Игровые показатели, лидерские качества в матче и дальнейшая карьера смоделированы исключительно для игры.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Всем привет. Так, кто у нас сегодня капитан?",
	        "Ну что, будем разбирать ошибки по ходу или после?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала план, потом импровизация.",
	        "Экономику смотрим, раунд не форсим."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, соберём пятёрку и разложим роли.",
	        "Залетаю, попробуем сыграть с головой."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, не успею.",
	        "Пас, перенесём на другой день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят выпуском, отвечу позже.",
	        "Вернусь чуть позже, пока в работе."
	      ]
	    }
	  }
	},
	{
	  "name": "Катя Клэп",
	  "role": "SUPPORT",
	  "base": 36,
	  "seed_elo": 900,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Видеоблогер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.16,
	    "TRAIN": 0.36,
	    "TEAM": 0.58,
	    "AIM": 0.22,
	    "DM": 0.12,
	    "REST": 1.72,
	    "OTHER": 2.08
	  },
	  "media_traits": [
	    "WARM",
	    82,
	    90,
	    64
	  ],
	  "media_goal": [
	    "Найти комфортную пятёрку и стать надёжной поддержкой на всех картах",
	    "Найти комфортную пятёрку и стать надёжной поддержкой на всех картах"
	  ],
	  "legend_stats": {
	    "start": [
	      36,
	      34,
	      38,
	      37,
	      39,
	      45,
	      44,
	      50,
	      48,
	      40
	    ],
	    "caps": [
	      56,
	      54,
	      59,
	      57,
	      60,
	      66,
	      64,
	      70,
	      67,
	      61
	    ],
	    "maps": [
	      37,
	      42,
	      38,
	      43,
	      39
	    ],
	    "consistency": 42,
	    "potential": 56,
	    "style": "Надёжная поддержка и адаптация к партнёрам"
	  },
	  "ru": "Катя Клэп — видеоблогер и автор развлекательного контента, известная творческой подачей и разнообразными форматами роликов. В ESPORTS CAREER SIMULATOR её версия — командный саппорт: гибко подстраивается под партнёров, поддерживает спокойную коммуникацию и постепенно наращивает стабильность. Все игровые рейтинги, навыки и результаты — вымышленная симуляция, а не оценка реальных способностей.",
	  "en": "Катя Клэп — видеоблогер и автор развлекательного контента, известная творческой подачей и разнообразными форматами роликов. В ESPORTS CAREER SIMULATOR её версия — командный саппорт: гибко подстраивается под партнёров, поддерживает спокойную коммуникацию и постепенно наращивает стабильность. Все игровые рейтинги, навыки и результаты — вымышленная симуляция, а не оценка реальных способностей.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Давайте поддерживать друг друга и играть спокойно.",
	        "Я на связи, какой план?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сыграю там, где команде нужнее.",
	        "Давайте вместе, без лишних соло-выходов."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "С удовольствием, зовите остальных.",
	        "Го, хорошая команда решает."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня не получится, отложим.",
	        "Пас на сегодня, но спасибо."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занята, позже напишу.",
	        "Немного позже, сейчас свои дела."
	      ]
	    }
	  }
	},
	{
	  "name": "Слава Марлоу",
	  "role": "RIFLER",
	  "base": 46,
	  "seed_elo": 1400,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальный продюсер и исполнитель",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.46,
	    "TRAIN": 0.86,
	    "TEAM": 0.76,
	    "AIM": 0.7,
	    "DM": 0.44,
	    "REST": 1.18,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    84,
	    58,
	    77
	  ],
	  "media_goal": [
	    "Отточить тайминги и выстроить собственный ритм командной игры",
	    "Отточить тайминги и выстроить собственный ритм командной игры"
	  ],
	  "legend_stats": {
	    "start": [
	      52,
	      50,
	      54,
	      51,
	      55,
	      50,
	      51,
	      57,
	      53,
	      49
	    ],
	    "caps": [
	      69,
	      66,
	      71,
	      68,
	      72,
	      68,
	      69,
	      75,
	      71,
	      67
	    ],
	    "maps": [
	      48,
	      53,
	      49,
	      54,
	      50
	    ],
	    "consistency": 54,
	    "potential": 67,
	    "style": "Ритм раундов и точные размены"
	  },
	  "ru": "Слава Марлоу — музыкальный продюсер, автор и исполнитель, известный работой с современным поп- и хип-хоп-звучанием. В ESPORTS CAREER SIMULATOR его версия переносит продюсерский подход в игру: анализирует ритм раундов, ценит тайминги и точные размены, но нуждается в балансе между подготовкой и импровизацией. Игровые параметры и карьера являются вымышленной интерпретацией для симуляции.",
	  "en": "Слава Марлоу — музыкальный продюсер, автор и исполнитель, известный работой с современным поп- и хип-хоп-звучанием. В ESPORTS CAREER SIMULATOR его версия переносит продюсерский подход в игру: анализирует ритм раундов, ценит тайминги и точные размены, но нуждается в балансе между подготовкой и импровизацией. Игровые параметры и карьера являются вымышленной интерпретацией для симуляции.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Давайте сначала разберём темп карты.",
	        "Я на связи, посмотрим тайминги."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Проверим план, затем подстроим темп.",
	        "Если размены синхронные, можно ускориться."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, сыграем пару карт и разберём.",
	        "Залетаю, если есть время на разминку."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят музыкой, не успею.",
	        "Пас, нужно закончить работу."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас в студии, отвечу позже.",
	        "Вернусь после сессии."
	      ]
	    }
	  }
	},
	{
	  "name": "Глад Валакас",
	  "role": "IGL",
	  "base": 39,
	  "seed_elo": 850,
	  "age": 41,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный стример",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.54,
	    "TEAM": 0.88,
	    "AIM": 0.4,
	    "DM": 0.35,
	    "REST": 1.12,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    44,
	    88,
	    57
	  ],
	  "media_goal": [
	    "Собрать голосовой стак и выиграть первый любительский кубок",
	    "Собрать голосовой стак и выиграть первый любительский кубок"
	  ],
	  "legend_stats": {
	    "start": [
	      32,
	      35,
	      34,
	      32,
	      38,
	      47,
	      44,
	      42,
	      61,
	      40
	    ],
	    "caps": [
	      55,
	      58,
	      56,
	      52,
	      59,
	      72,
	      65,
	      68,
	      82,
	      63
	    ],
	    "maps": [
	      41,
	      44,
	      36,
	      39,
	      34
	    ],
	    "consistency": 39,
	    "potential": 64,
	    "style": "Необычные коллы и импровизация"
	  },
	  "ru": "В игровом мире Глад Валакас — комедийный стример с ярким голосовым образом. Предпочитает необычные командные коллы, импровизацию и редкие вечерние катки; механика требует терпеливой практики. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "В игровом мире Глад Валакас — комедийный стример с ярким голосовым образом. Предпочитает необычные командные коллы, импровизацию и редкие вечерние катки; механика требует терпеливой практики. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, командование на связи. Что за карта?",
	        "Всем привет, только давайте без хаоса на закупе."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Ща придумаем план, сначала раскидку проверьте.",
	        "Дайте инфу, я попробую собрать раунд."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю, но сначала определимся кто коллит.",
	        "Го, если все на связи."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня без каток, эфир по расписанию.",
	        "Пас, отложим наш гениальный план."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас записываю эфир, потом в дискорд.",
	        "На работе, позже отвечу."
	      ]
	    }
	  }
	},
	{
	  "name": "Иван Золо",
	  "role": "SUPPORT",
	  "base": 26,
	  "seed_elo": 400,
	  "age": 22,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный блогер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.6,
	    "TRAIN": 0.9,
	    "TEAM": 0.78,
	    "AIM": 0.6,
	    "DM": 0.58,
	    "REST": 1.28,
	    "OTHER": 1.18
	  },
	  "media_traits": [
	    "WARM",
	    72,
	    83,
	    66
	  ],
	  "media_goal": [
	    "Научиться уверенно играть на всех картах и заработать десятый уровень",
	    "Научиться уверенно играть на всех картах и заработать десятый уровень"
	  ],
	  "legend_stats": {
	    "start": [
	      24,
	      25,
	      22,
	      26,
	      25,
	      28,
	      29,
	      30,
	      40,
	      24
	    ],
	    "caps": [
	      57,
	      59,
	      55,
	      60,
	      58,
	      61,
	      65,
	      67,
	      75,
	      60
	    ],
	    "maps": [
	      27,
	      24,
	      20,
	      19,
	      23
	    ],
	    "consistency": 31,
	    "potential": 61,
	    "style": "Базовая командная поддержка"
	  },
	  "ru": "В этой игровой интерпретации Иван Золо только начинает соревновательный путь. Осваивает позиции, гранаты и стрельбу по шагам, ищет терпеливую команду и постепенно учится принимать решения без подсказок. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "В этой игровой интерпретации Иван Золо только начинает соревновательный путь. Осваивает позиции, гранаты и стрельбу по шагам, ищет терпеливую команду и постепенно учится принимать решения без подсказок. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Я пока учусь, какая карта?",
	        "Здорово, подскажи куда идти в первом раунде."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Го, я возьму гранаты и помогу на выходе.",
	        "Я сначала разминку сделаю, потом катку."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Спасибо, давайте вместе сыграем.",
	        "Готов, только скажите план."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня лучше потренируюсь сам.",
	        "Не смогу, у меня запись."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят роликом, потом отвечу.",
	        "Чуть позже, пока не за компьютером."
	      ]
	    }
	  }
	},
	{
	  "name": "Зубарев",
	  "role": "IGL",
	  "base": 42,
	  "seed_elo": 1100,
	  "age": 39,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Блогер и ведущий",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.75,
	    "TRAIN": 0.65,
	    "TEAM": 1.14,
	    "AIM": 0.52,
	    "DM": 0.4,
	    "REST": 1.16,
	    "OTHER": 1.3
	  },
	  "media_traits": [
	    "WARM",
	    76,
	    92,
	    79
	  ],
	  "media_goal": [
	    "Набрать постоянную пятёрку и довести её до финала кубка",
	    "Набрать постоянную пятёрку и довести её до финала кубка"
	  ],
	  "legend_stats": {
	    "start": [
	      35,
	      37,
	      35,
	      36,
	      40,
	      49,
	      46,
	      46,
	      68,
	      42
	    ],
	    "caps": [
	      57,
	      60,
	      56,
	      59,
	      62,
	      76,
	      71,
	      73,
	      84,
	      66
	    ],
	    "maps": [
	      45,
	      48,
	      42,
	      39,
	      43
	    ],
	    "consistency": 48,
	    "potential": 69,
	    "style": "Капитанская коммуникация и темп"
	  },
	  "ru": "Игровая версия Зубарева совмещает съёмки и эфиры с любительской карьерой капитана. Сильная сторона персонажа — организация команды; результат зависит от сыгранности, тренировки стрельбы и свободного времени. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровая версия Зубарева совмещает съёмки и эфиры с любительской карьерой капитана. Сильная сторона персонажа — организация команды; результат зависит от сыгранности, тренировки стрельбы и свободного времени. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, соберёмся нормально и сыграем.",
	        "Здорово! Кто отвечает за раскидку?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала разберём роли, потом в очередь.",
	        "Не распыляемся, держимся вместе."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, зови остальных, сыграем.",
	        "Го, только договоримся по времени."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмки, перенесём.",
	        "Пас, команде тоже нужен выходной."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Я на записи, напишу как освобожусь.",
	        "Сейчас по работе занят."
	      ]
	    }
	  }
	},
	{
	  "name": "Stint",
	  "role": "RIFLER",
	  "base": 55,
	  "seed_elo": 1700,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стример и контентмейкер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.08,
	    "TRAIN": 0.88,
	    "TEAM": 1.03,
	    "AIM": 0.92,
	    "DM": 0.76,
	    "REST": 1.02,
	    "OTHER": 1.12
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    65,
	    82,
	    85
	  ],
	  "media_goal": [
	    "Закрепиться в десятке уровня и собрать состав для медийного LAN",
	    "Закрепиться в десятке уровня и собрать состав для медийного LAN"
	  ],
	  "legend_stats": {
	    "start": [
	      57,
	      56,
	      55,
	      53,
	      59,
	      52,
	      53,
	      49,
	      62,
	      54
	    ],
	    "caps": [
	      77,
	      75,
	      76,
	      73,
	      79,
	      72,
	      74,
	      70,
	      82,
	      76
	    ],
	    "maps": [
	      60,
	      55,
	      49,
	      51,
	      55
	    ],
	    "consistency": 58,
	    "potential": 76,
	    "style": "Активные размены и медийные стаки"
	  },
	  "ru": "Вымышленная версия Stint играет между эфирами, предпочитает активные размены и совместные катки с другими авторами. Тренировки и стабильная пятёрка помогают ему превратить любительский рейтинг в соревновательную карьеру. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Вымышленная версия Stint играет между эфирами, предпочитает активные размены и совместные катки с другими авторами. Тренировки и стабильная пятёрка помогают ему превратить любительский рейтинг в соревновательную карьеру. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, что по стаку на вечер?",
	        "Привет, есть место под рифлера?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Погнали, сначала пару минут разогрев.",
	        "Давайте играть на трейдах, без одиночных пиков."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, я готов, скинь инвайт.",
	        "Залетаю, если все уже в лобби."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня эфир забит, завтра можно.",
	        "Пас, не хочу играть уставшим."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас в эфире другой формат, позже.",
	        "На записи, потом гляну личку."
	      ]
	    }
	  }
	},
	{
	  "name": "Mazellov",
	  "role": "ENTRY",
	  "base": 50,
	  "seed_elo": 1450,
	  "age": 25,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стример и музыкальный исполнитель",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.81,
	    "TRAIN": 0.82,
	    "TEAM": 0.75,
	    "AIM": 0.9,
	    "DM": 0.68,
	    "REST": 1.12,
	    "OTHER": 1.36
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    59,
	    75,
	    81
	  ],
	  "media_goal": [
	    "Совместить музыку с карьерой энтри и выработать стабильный первый контакт",
	    "Совместить музыку с карьерой энтри и выработать стабильный первый контакт"
	  ],
	  "legend_stats": {
	    "start": [
	      54,
	      56,
	      47,
	      53,
	      50,
	      45,
	      46,
	      40,
	      51,
	      52
	    ],
	    "caps": [
	      75,
	      77,
	      68,
	      74,
	      72,
	      67,
	      69,
	      62,
	      73,
	      75
	    ],
	    "maps": [
	      54,
	      48,
	      45,
	      43,
	      50
	    ],
	    "consistency": 48,
	    "potential": 72,
	    "style": "Резкий первый контакт и смена темпа"
	  },
	  "ru": "Игровой Mazellov чередует музыкальную работу с соревновательными сессиями. Любит быстрый первый контакт, но учится не форсировать раунды; рост определяется регулярностью практики и восстановлением после загруженных дней. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровой Mazellov чередует музыкальную работу с соревновательными сессиями. Любит быстрый первый контакт, но учится не форсировать раунды; рост определяется регулярностью практики и восстановлением после загруженных дней. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, что по темпу?",
	        "Привет, есть катка после студии?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я первым выйду под флеш, только разменяйте.",
	        "Давайте чередовать быстрые и медленные раунды."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, час свободен.",
	        "Залетаю после разминки."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня студия, не обещаю катку.",
	        "Отложим, нужно восстановиться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи трека, потом напишу.",
	        "Сейчас музыкальные дела."
	      ]
	    }
	  }
	},
	{
	  "name": "Frame Tamer",
	  "role": "AWP",
	  "base": 57,
	  "seed_elo": 1850,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Игровой стример",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.18,
	    "TRAIN": 1.12,
	    "TEAM": 0.82,
	    "AIM": 1.1,
	    "DM": 0.95,
	    "REST": 0.95,
	    "OTHER": 1.05
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    81,
	    64,
	    89
	  ],
	  "media_goal": [
	    "Стать стабильным снайпером и попасть на серьёзный турнир",
	    "Стать стабильным снайпером и попасть на серьёзный турнир"
	  ],
	  "legend_stats": {
	    "start": [
	      60,
	      66,
	      45,
	      57,
	      61,
	      58,
	      61,
	      49,
	      53,
	      60
	    ],
	    "caps": [
	      80,
	      83,
	      65,
	      77,
	      82,
	      77,
	      81,
	      69,
	      74,
	      81
	    ],
	    "maps": [
	      62,
	      59,
	      56,
	      53,
	      55
	    ],
	    "consistency": 63,
	    "potential": 79,
	    "style": "Точные первые выстрелы и контроль углов"
	  },
	  "ru": "Вымышленный Frame Tamer строит карьеру вокруг снайперской роли, точного удержания углов и планомерного разбора демо. Эфиры ограничивают расписание, но самостоятельная тренировка и сильные соперники помогают развиваться. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Вымышленный Frame Tamer строит карьеру вокруг снайперской роли, точного удержания углов и планомерного разбора демо. Эфиры ограничивают расписание, но самостоятельная тренировка и сильные соперники помогают развиваться. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, какой маппул на сегодня?",
	        "Здорово, давай сначала проверим роли."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я на AWP, держу линию, не форсируйте.",
	        "Сыграем от инфы, потом разберём ошибки."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, если есть время на разминку.",
	        "Принимаю, давай сыграем серию."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня уже отыграл лимит, завтра.",
	        "Не успею, запись по расписанию."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас смотрю демо, позже отвечу.",
	        "В эфире, напишу после."
	      ]
	    }
	  }
	},
	{
	  "name": "Лололошка",
	  "role": "SUPPORT",
	  "base": 40,
	  "seed_elo": 950,
	  "age": 28,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Игровой видеоблогер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.67,
	    "TRAIN": 1.05,
	    "TEAM": 0.94,
	    "AIM": 0.65,
	    "DM": 0.62,
	    "REST": 1.18,
	    "OTHER": 1.28
	  },
	  "media_traits": [
	    "LOYAL",
	    87,
	    79,
	    72
	  ],
	  "media_goal": [
	    "Изучить все карты и пройти путь от любителя до стабильного турнирного игрока",
	    "Изучить все карты и пройти путь от любителя до стабильного турнирного игрока"
	  ],
	  "legend_stats": {
	    "start": [
	      36,
	      39,
	      34,
	      37,
	      39,
	      45,
	      45,
	      49,
	      56,
	      38
	    ],
	    "caps": [
	      65,
	      68,
	      62,
	      66,
	      68,
	      73,
	      74,
	      78,
	      79,
	      67
	    ],
	    "maps": [
	      42,
	      44,
	      39,
	      36,
	      38
	    ],
	    "consistency": 47,
	    "potential": 71,
	    "style": "Освоение гранат и командная поддержка"
	  },
	  "ru": "Лололошка в игровом мире совмещает выпуск игровых историй с освоением Counter-Strike. Выбирает командную поддержку, постепенно расширяет пул карт и ищет друзей, с которыми можно спокойно совершенствовать навыки. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Лололошка в игровом мире совмещает выпуск игровых историй с освоением Counter-Strike. Выбирает командную поддержку, постепенно расширяет пул карт и ищет друзей, с которыми можно спокойно совершенствовать навыки. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Давайте освоим новую карту.",
	        "Здорово, что сегодня тренируем?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я закуплю флешки, скажите когда выход.",
	        "Сначала отработаем гранаты, потом рейтинг."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Конечно, давайте вместе.",
	        "Го, если успеем до записи серии."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, перенесём на другой день.",
	        "Пока пас, хочу закончить тренировку."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Снимаю серию, позже буду свободен.",
	        "На монтаже, потом отвечу."
	      ]
	    }
	  }
	},
	{
	  "name": "Фрост",
	  "role": "ENTRY",
	  "base": 45,
	  "seed_elo": 1200,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Игровой видеоблогер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.86,
	    "TRAIN": 0.79,
	    "TEAM": 0.88,
	    "AIM": 1,
	    "DM": 0.88,
	    "REST": 1.06,
	    "OTHER": 1.25
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    61,
	    84,
	    73
	  ],
	  "media_goal": [
	    "Выиграть любительский кубок, не жертвуя качеством ради эффектных моментов",
	    "Выиграть любительский кубок, не жертвуя качеством ради эффектных моментов"
	  ],
	  "legend_stats": {
	    "start": [
	      47,
	      50,
	      44,
	      49,
	      46,
	      40,
	      41,
	      38,
	      55,
	      48
	    ],
	    "caps": [
	      70,
	      74,
	      67,
	      73,
	      69,
	      64,
	      66,
	      62,
	      76,
	      72
	    ],
	    "maps": [
	      49,
	      45,
	      42,
	      40,
	      43
	    ],
	    "consistency": 43,
	    "potential": 70,
	    "style": "Агрессивные выходы и игровые челленджи"
	  },
	  "ru": "Фрост в игровом мире записывает развлекательные игровые форматы и пробует себя в соревновательных челленджах. Быстрые выходы создают яркие моменты, но работа над разменами и дисциплиной определяет его дальнейший прогресс. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Фрост в игровом мире записывает развлекательные игровые форматы и пробует себя в соревновательных челленджах. Быстрые выходы создают яркие моменты, но работа над разменами и дисциплиной определяет его дальнейший прогресс. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, какой сегодня челлендж?",
	        "Привет, собираем нормальную пятёрку?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте быстро на точку, но под гранаты.",
	        "Я беру первый контакт, прикройте."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, это будет интересная катка.",
	        "Залетаю, давайте без рандома."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня уже отснял сессию, пас.",
	        "Давай завтра, силы нужны."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас запись ролика, отпишусь.",
	        "На съёмках, пока не в игре."
	      ]
	    }
	  }
	},
	{
	  "name": "BadComedian",
	  "role": "IGL",
	  "base": 43,
	  "seed_elo": 1050,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Автор кинообзоров",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.58,
	    "TRAIN": 0.93,
	    "TEAM": 0.86,
	    "AIM": 0.49,
	    "DM": 0.39,
	    "REST": 1.2,
	    "OTHER": 1.44
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    54,
	    67
	  ],
	  "media_goal": [
	    "Собрать библиотеку демо и научиться исправлять ошибки до следующего матча",
	    "Собрать библиотеку демо и научиться исправлять ошибки до следующего матча"
	  ],
	  "legend_stats": {
	    "start": [
	      36,
	      34,
	      36,
	      35,
	      40,
	      56,
	      52,
	      53,
	      59,
	      45
	    ],
	    "caps": [
	      58,
	      56,
	      60,
	      58,
	      63,
	      80,
	      75,
	      77,
	      79,
	      69
	    ],
	    "maps": [
	      45,
	      49,
	      43,
	      48,
	      41
	    ],
	    "consistency": 54,
	    "potential": 71,
	    "style": "Детальный разбор и тактическая дисциплина"
	  },
	  "ru": "Игровая версия BadComedian переносит привычку разбирать сюжеты в анализ раундов. Редко играет длинные серии из-за работы над обзорами, зато ценит понятные решения, командную экономику и последовательное исправление ошибок. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровая версия BadComedian переносит привычку разбирать сюжеты в анализ раундов. Редко играет длинные серии из-за работы над обзорами, зато ценит понятные решения, командную экономику и последовательное исправление ошибок. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, давай без сюжетных дыр в закупе.",
	        "Здорово, у этого плана есть второй акт?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Разберём предыдущий раунд и сыграем иначе.",
	        "Сначала экономику посчитаем, затем выходим."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, сыграю пару карт.",
	        "Готов, но потом посмотрим демку."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня монтаж, катку отложим.",
	        "Пас, сейчас важнее закончить выпуск."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Пишу сценарий обзора, позже отвечу.",
	        "Сейчас на монтаже."
	      ]
	    }
	  }
	},
	{
	  "name": "Стас Ай Как Просто",
	  "role": "SUPPORT",
	  "base": 41,
	  "seed_elo": 1000,
	  "age": 37,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Автор технических обзоров",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.64,
	    "TRAIN": 1.02,
	    "TEAM": 0.79,
	    "AIM": 0.74,
	    "DM": 0.55,
	    "REST": 1.1,
	    "OTHER": 1.38
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    69,
	    62,
	    74
	  ],
	  "media_goal": [
	    "Настроить комфортную игровую систему и поднять рейтинг за счёт практики",
	    "Настроить комфортную игровую систему и поднять рейтинг за счёт практики"
	  ],
	  "legend_stats": {
	    "start": [
	      40,
	      42,
	      38,
	      37,
	      44,
	      46,
	      45,
	      52,
	      48,
	      41
	    ],
	    "caps": [
	      65,
	      69,
	      63,
	      62,
	      73,
	      72,
	      70,
	      78,
	      72,
	      66
	    ],
	    "maps": [
	      46,
	      44,
	      40,
	      42,
	      39
	    ],
	    "consistency": 52,
	    "potential": 69,
	    "style": "Стабильная техника и практичная раскидка"
	  },
	  "ru": "Стас Ай Как Просто представлен как автор технического контента, который в вымышленной карьере интересуется стабильным FPS, настройками и повторяемыми упражнениями. Он развивает командную поддержку и играет в свободные от записи часы. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Стас Ай Как Просто представлен как автор технического контента, который в вымышленной карьере интересуется стабильным FPS, настройками и повторяемыми упражнениями. Он развивает командную поддержку и играет в свободные от записи часы. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, сначала проверю настройки.",
	        "Здорово, что по серверу и карте?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не меняем сенсу посреди игры, отработаем план.",
	        "Я возьму утилити, разыграем спокойно."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если есть полный стак.",
	        "Залетаю, настройки уже проверил."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня записываю обзор, не успею.",
	        "Пас, перенесём на свободный день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас тестирую оборудование, потом отвечу.",
	        "На записи, вернусь позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Юлик",
	  "role": "SUPPORT",
	  "base": 40,
	  "seed_elo": 950,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный видеоблогер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.66,
	    "TRAIN": 0.68,
	    "TEAM": 1.05,
	    "AIM": 0.55,
	    "DM": 0.42,
	    "REST": 1.16,
	    "OTHER": 1.33
	  },
	  "media_traits": [
	    "WARM",
	    78,
	    89,
	    61
	  ],
	  "media_goal": [
	    "Собрать дружеский стак и научиться выигрывать за счёт поддержки",
	    "Собрать дружеский стак и научиться выигрывать за счёт поддержки"
	  ],
	  "legend_stats": {
	    "start": [
	      36,
	      38,
	      35,
	      39,
	      39,
	      45,
	      43,
	      48,
	      62,
	      38
	    ],
	    "caps": [
	      58,
	      60,
	      57,
	      62,
	      63,
	      69,
	      67,
	      74,
	      81,
	      62
	    ],
	    "maps": [
	      43,
	      39,
	      35,
	      40,
	      37
	    ],
	    "consistency": 47,
	    "potential": 67,
	    "style": "Командные флешки и лёгкая коммуникация"
	  },
	  "ru": "В игровой версии Юлик совмещает развлекательные съёмки и совместные эфиры с любительским FACEIT. Он ищет комфортную пятёрку, помогает гранатами и учится не терять концентрацию после неудачных раундов. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "В игровой версии Юлик совмещает развлекательные съёмки и совместные эфиры с любительским FACEIT. Он ищет комфортную пятёрку, помогает гранатами и учится не терять концентрацию после неудачных раундов. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто сегодня в нашей пятёрке?",
	        "Здорово, главное — не забыть разминку."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держу флешку, скажи когда кидать.",
	        "Давайте вместе, соло уже наигрались."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если ребята тоже свободны.",
	        "Залетаю на пару карт."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка, давай завтра.",
	        "Пас, хочу спокойно отдохнуть."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На монтаже, позже отвечу.",
	        "Сейчас пишем ролик, потом в лобби."
	      ]
	    }
	  }
	},
	{
	  "name": "Руслан Усачев",
	  "role": "IGL",
	  "base": 44,
	  "seed_elo": 1100,
	  "age": 32,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Автор видео и ведущий",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.63,
	    "TRAIN": 0.88,
	    "TEAM": 0.94,
	    "AIM": 0.46,
	    "DM": 0.39,
	    "REST": 1.1,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    88,
	    73,
	    71
	  ],
	  "media_goal": [
	    "Собрать стабильный маппул и довести команду до финала любительской лиги",
	    "Собрать стабильный маппул и довести команду до финала любительской лиги"
	  ],
	  "legend_stats": {
	    "start": [
	      37,
	      39,
	      36,
	      37,
	      43,
	      56,
	      52,
	      48,
	      60,
	      43
	    ],
	    "caps": [
	      59,
	      63,
	      58,
	      60,
	      65,
	      80,
	      76,
	      73,
	      82,
	      66
	    ],
	    "maps": [
	      46,
	      49,
	      43,
	      45,
	      42
	    ],
	    "consistency": 54,
	    "potential": 71,
	    "style": "Последовательное планирование и контроль экономики"
	  },
	  "ru": "Игровая интерпретация Руслана Усачева строит карьеру капитана вокруг анализа результатов и понятных планов. Съёмки ограничивают время на рейтинговые матчи, а разбор ошибок и стабильная коммуникация становятся его игровым преимуществом. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровая интерпретация Руслана Усачева строит карьеру капитана вокруг анализа результатов и понятных планов. Съёмки ограничивают время на рейтинговые матчи, а разбор ошибок и стабильная коммуникация становятся его игровым преимуществом. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть план на сегодня?",
	        "Здорово, какие карты будем играть?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала посчитаем закуп, потом решим.",
	        "Давайте проверим, почему не вышел прошлый раунд."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, если сыграем организованно.",
	        "Принимаю, только без пяти разных коллов."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, перенесём.",
	        "Пас, запланирован выпуск."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят сценарием.",
	        "На съёмке, отвечу позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Антон Лапенко",
	  "role": "RIFLER",
	  "base": 35,
	  "seed_elo": 700,
	  "age": 39,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Актёр и автор комедийного контента",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.46,
	    "TRAIN": 0.65,
	    "TEAM": 0.76,
	    "AIM": 0.44,
	    "DM": 0.33,
	    "REST": 1.27,
	    "OTHER": 1.55
	  },
	  "media_traits": [
	    "RESERVED",
	    82,
	    58,
	    56
	  ],
	  "media_goal": [
	    "Освоить базовую стрельбу и выиграть свой первый матч против сыгранного стака",
	    "Освоить базовую стрельбу и выиграть свой первый матч против сыгранного стака"
	  ],
	  "legend_stats": {
	    "start": [
	      34,
	      33,
	      32,
	      35,
	      36,
	      39,
	      41,
	      38,
	      49,
	      37
	    ],
	    "caps": [
	      59,
	      57,
	      57,
	      60,
	      61,
	      65,
	      68,
	      64,
	      73,
	      62
	    ],
	    "maps": [
	      37,
	      39,
	      32,
	      35,
	      34
	    ],
	    "consistency": 40,
	    "potential": 62,
	    "style": "Неспешная позиционная игра"
	  },
	  "ru": "Вымышленный Антон Лапенко приходит в CS между актёрскими проектами. Предпочитает спокойную позиционную игру, пробует разные роли и старается находить время на практику даже при плотном графике. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Вымышленный Антон Лапенко приходит в CS между актёрскими проектами. Предпочитает спокойную позиционную игру, пробует разные роли и старается находить время на практику даже при плотном графике. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здравствуйте, коллеги, какая сегодня карта?",
	        "Добрый вечер, начинаем репетицию раунда?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подожду на позиции, скажите когда выходить.",
	        "Давайте без спешки, сначала план."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, одну карту успею.",
	        "Согласен, если не до поздней ночи."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня репетиция, не выйдет.",
	        "Пас, выспаться бы сначала."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На съёмочной площадке, чуть позже.",
	        "Сейчас занят сценой, вернусь после."
	      ]
	    }
	  }
	},
	{
	  "name": "Дмитрий Пучков",
	  "role": "IGL",
	  "base": 43,
	  "seed_elo": 1150,
	  "age": 63,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Автор и ведущий",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.58,
	    "TRAIN": 0.72,
	    "TEAM": 0.83,
	    "AIM": 0.44,
	    "DM": 0.3,
	    "REST": 1.33,
	    "OTHER": 1.37
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    85,
	    48,
	    62
	  ],
	  "media_goal": [
	    "Научиться руководить обороной и выиграть кубок за счёт тактики",
	    "Научиться руководить обороной и выиграть кубок за счёт тактики"
	  ],
	  "legend_stats": {
	    "start": [
	      35,
	      31,
	      40,
	      34,
	      41,
	      58,
	      57,
	      49,
	      57,
	      43
	    ],
	    "caps": [
	      55,
	      52,
	      62,
	      56,
	      64,
	      79,
	      80,
	      72,
	      76,
	      65
	    ],
	    "maps": [
	      46,
	      49,
	      40,
	      51,
	      39
	    ],
	    "consistency": 57,
	    "potential": 69,
	    "style": "Оборона, дисциплина и чтение раунда"
	  },
	  "ru": "В игровой модели Дмитрий Пучков предпочитает позиционную дисциплину, заранее распределяет обязанности и ценит чёткую информацию. Время на игровые сессии ограничено работой; карьерный прогресс зависит от практики и общей возрастной модели. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "В игровой модели Дмитрий Пучков предпочитает позиционную дисциплину, заранее распределяет обязанности и ценит чёткую информацию. Время на игровые сессии ограничено работой; карьерный прогресс зависит от практики и общей возрастной модели. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Приветствую, кто командует?",
	        "Добрый день, определимся с позициями."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не бегите по одному, держите размен.",
	        "Сначала информация, потом решение."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, сыграем организованно.",
	        "Готов, если состав собран."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня работы хватает, потом.",
	        "Пас, на сегодня достаточно."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи, отвечу после.",
	        "Сейчас готовлю выпуск."
	      ]
	    }
	  }
	},
	{
	  "name": "Виталий Цаль",
	  "role": "RIFLER",
	  "base": 51,
	  "seed_elo": 1450,
	  "age": 38,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Игровой обозреватель",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.84,
	    "TRAIN": 0.93,
	    "TEAM": 0.76,
	    "AIM": 0.77,
	    "DM": 0.71,
	    "REST": 1.08,
	    "OTHER": 1.27
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    74,
	    68,
	    76
	  ],
	  "media_goal": [
	    "Освоить новые карты и сохранить стабильный рейтинг после смены меты",
	    "Освоить новые карты и сохранить стабильный рейтинг после смены меты"
	  ],
	  "legend_stats": {
	    "start": [
	      52,
	      50,
	      53,
	      49,
	      54,
	      55,
	      52,
	      47,
	      51,
	      50
	    ],
	    "caps": [
	      73,
	      72,
	      75,
	      71,
	      77,
	      77,
	      74,
	      69,
	      73,
	      73
	    ],
	    "maps": [
	      55,
	      50,
	      48,
	      52,
	      46
	    ],
	    "consistency": 56,
	    "potential": 73,
	    "style": "Адаптация к патчам и контроль спрея"
	  },
	  "ru": "Игровая версия Виталия Цаля сочетает обзоры игр с соревновательной практикой. Персонаж предпочитает адаптироваться к изменениям меты, разбирать карты и отрабатывать контроль очереди, а занятость контентом ограничивает число матчей. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровая версия Виталия Цаля сочетает обзоры игр с соревновательной практикой. Персонаж предпочитает адаптироваться к изменениям меты, разбирать карты и отрабатывать контроль очереди, а занятость контентом ограничивает число матчей. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что нового в мете?",
	        "Здорово, какую карту сегодня проверяем?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Проверим этот угол после флешки.",
	        "Давайте не повторять старую ошибку."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, как раз есть время на игру.",
	        "Принимаю, пару карт и разбор."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня готовлю обзор, позже.",
	        "Пас, лучше закончу тренировку."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас записываю материал.",
	        "На монтаже, напишу вечером."
	      ]
	    }
	  }
	},
	{
	  "name": "itpedia",
	  "role": "AWP",
	  "base": 53,
	  "seed_elo": 1550,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Автор технологического и игрового контента",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.88,
	    "TRAIN": 1.08,
	    "TEAM": 0.72,
	    "AIM": 1.05,
	    "DM": 0.78,
	    "REST": 0.98,
	    "OTHER": 1.29
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    83,
	    55,
	    83
	  ],
	  "media_goal": [
	    "Выработать стабильную снайперскую игру с измеримым прогрессом",
	    "Выработать стабильную снайперскую игру с измеримым прогрессом"
	  ],
	  "legend_stats": {
	    "start": [
	      55,
	      60,
	      42,
	      51,
	      58,
	      53,
	      55,
	      45,
	      48,
	      55
	    ],
	    "caps": [
	      78,
	      82,
	      63,
	      73,
	      80,
	      75,
	      78,
	      67,
	      70,
	      78
	    ],
	    "maps": [
	      57,
	      54,
	      48,
	      52,
	      49
	    ],
	    "consistency": 59,
	    "potential": 76,
	    "style": "Точное удержание углов и механическая практика"
	  },
	  "ru": "Вымышленный itpedia интересуется технической стороной Counter-Strike, но в матче результат определяется его реальными игровыми параметрами. Он уделяет внимание AWP, точности первого выстрела и регулярной разминке, совмещая её с работой над контентом. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Вымышленный itpedia интересуется технической стороной Counter-Strike, но в матче результат определяется его реальными игровыми параметрами. Он уделяет внимание AWP, точности первого выстрела и регулярной разминке, совмещая её с работой над контентом. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, разминка уже была?",
	        "Здорово, давай проверим карту."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держу линию, не перекрывайте обзор.",
	        "Не меняем настройки после каждого промаха."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, только закончу упражнение.",
	        "Залетаю на серию."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят обзором.",
	        "Пас, нужно закончить работу."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас записываю технический материал.",
	        "На монтаже, позже отвечу."
	      ]
	    }
	  }
	},
	{
	  "name": "Саша Спилберг",
	  "role": "SUPPORT",
	  "base": 32,
	  "seed_elo": 650,
	  "age": 28,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Видеоблогер",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.39,
	    "TRAIN": 0.62,
	    "TEAM": 0.83,
	    "AIM": 0.39,
	    "DM": 0.29,
	    "REST": 1.28,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "WARM",
	    86,
	    79,
	    53
	  ],
	  "media_goal": [
	    "Освоить полезные гранаты и провести первый полный турнир с друзьями",
	    "Освоить полезные гранаты и провести первый полный турнир с друзьями"
	  ],
	  "legend_stats": {
	    "start": [
	      29,
	      31,
	      27,
	      32,
	      33,
	      37,
	      36,
	      42,
	      56,
	      30
	    ],
	    "caps": [
	      54,
	      56,
	      52,
	      57,
	      58,
	      62,
	      63,
	      70,
	      77,
	      56
	    ],
	    "maps": [
	      34,
	      36,
	      30,
	      31,
	      32
	    ],
	    "consistency": 39,
	    "potential": 59,
	    "style": "Аккуратная помощь и спокойный темп"
	  },
	  "ru": "Саша Спилберг в игровой версии участвует в любительских матчах между творческими проектами. Персонаж постепенно осваивает командную поддержку, предпочитает дружеские составы и развивает уверенность в соревновательных ситуациях. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Саша Спилберг в игровой версии участвует в любительских матчах между творческими проектами. Персонаж постепенно осваивает командную поддержку, предпочитает дружеские составы и развивает уверенность в соревновательных ситуациях. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Какую карту сегодня учим?",
	        "Всем привет, есть место в команде?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Скажи когда кидать флешку, я помогу.",
	        "Давайте вместе и без спешки."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "С удовольствием, если есть время.",
	        "Го, сыграем одну карту."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка, не получится.",
	        "Пас, договоримся на выходных."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занята записью.",
	        "На монтаже, потом отвечу."
	      ]
	    }
	  }
	},
	{
	  "name": "Клава Кока",
	  "role": "SUPPORT",
	  "base": 31,
	  "seed_elo": 600,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальная исполнительница",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.37,
	    "TRAIN": 0.64,
	    "TEAM": 0.89,
	    "AIM": 0.41,
	    "DM": 0.3,
	    "REST": 1.32,
	    "OTHER": 1.61
	  },
	  "media_traits": [
	    "LOYAL",
	    83,
	    88,
	    60
	  ],
	  "media_goal": [
	    "Выиграть благоприятную серию матчей между концертами и собрать постоянных друзей",
	    "Выиграть благоприятную серию матчей между концертами и собрать постоянных друзей"
	  ],
	  "legend_stats": {
	    "start": [
	      29,
	      30,
	      28,
	      33,
	      31,
	      36,
	      38,
	      43,
	      58,
	      31
	    ],
	    "caps": [
	      53,
	      54,
	      53,
	      58,
	      55,
	      63,
	      65,
	      70,
	      79,
	      57
	    ],
	    "maps": [
	      34,
	      37,
	      30,
	      32,
	      31
	    ],
	    "consistency": 41,
	    "potential": 60,
	    "style": "Ритм команды и аккуратные размены"
	  },
	  "ru": "Игровая версия Клавы Коки чередует музыкальную работу с редкими соревновательными сессиями. Предпочитает командную поддержку и синхронные выходы, а плотный график выступлений ограничивает доступность для FACEIT. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровая версия Клавы Коки чередует музыкальную работу с редкими соревновательными сессиями. Предпочитает командную поддержку и синхронные выходы, а плотный график выступлений ограничивает доступность для FACEIT. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Есть время на пару раундов.",
	        "Здорово, кто сегодня играет вместе?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте в одном темпе, я помогу гранатой.",
	        "Подожду команду, не пойду одна."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, пока свободна после репетиции.",
	        "Принимаю, только без марафона."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня концерт, перенесём.",
	        "Пас, нужно восстановиться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На репетиции, позже отвечу.",
	        "Сейчас в студии."
	      ]
	    }
	  }
	},
	{
	  "name": "Инстасамка",
	  "role": "ENTRY",
	  "base": 35,
	  "seed_elo": 750,
	  "age": 26,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальная исполнительница",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.51,
	    "TRAIN": 0.6,
	    "TEAM": 0.77,
	    "AIM": 0.64,
	    "DM": 0.48,
	    "REST": 1.16,
	    "OTHER": 1.58
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    56,
	    82,
	    76
	  ],
	  "media_goal": [
	    "Добраться до среднего рейтинга и победить в медийном кубке",
	    "Добраться до среднего рейтинга и победить в медийном кубке"
	  ],
	  "legend_stats": {
	    "start": [
	      36,
	      40,
	      31,
	      37,
	      36,
	      34,
	      33,
	      29,
	      53,
	      38
	    ],
	    "caps": [
	      63,
	      68,
	      58,
	      65,
	      64,
	      60,
	      59,
	      56,
	      76,
	      65
	    ],
	    "maps": [
	      39,
	      35,
	      32,
	      31,
	      34
	    ],
	    "consistency": 37,
	    "potential": 64,
	    "style": "Быстрые выходы и заметные моменты"
	  },
	  "ru": "Вымышленная Инстасамка совмещает музыкальные проекты с медийными матчами. В игре предпочитает активную роль, но должна развивать контроль движения, терпение и взаимодействие с командой, чтобы эффектные выходы приносили победы. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Вымышленная Инстасамка совмещает музыкальные проекты с медийными матчами. В игре предпочитает активную роль, но должна развивать контроль движения, терпение и взаимодействие с командой, чтобы эффектные выходы приносили победы. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что по катке?",
	        "Здорово, стак уже собран?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Выхожу первой, дайте нормальную флешку.",
	        "Давайте заберём раунд без лишней суеты."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть свободное окно.",
	        "Залетаю, если все готовы."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, не успею.",
	        "Пас, после выступления отдохну."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на съёмке клипа.",
	        "В студии, позже отвечу."
	      ]
	    }
	  }
	},
	{
	  "name": "SQWOZ BAB",
	  "role": "RIFLER",
	  "base": 46,
	  "seed_elo": 1200,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальный исполнитель",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.8,
	    "TEAM": 0.92,
	    "AIM": 0.75,
	    "DM": 0.58,
	    "REST": 1.12,
	    "OTHER": 1.41
	  },
	  "media_traits": [
	    "WARM",
	    72,
	    86,
	    74
	  ],
	  "media_goal": [
	    "Собрать музыкально-медийный стак и отработать командный темп",
	    "Собрать музыкально-медийный стак и отработать командный темп"
	  ],
	  "legend_stats": {
	    "start": [
	      47,
	      49,
	      44,
	      48,
	      47,
	      46,
	      44,
	      43,
	      60,
	      46
	    ],
	    "caps": [
	      70,
	      72,
	      68,
	      72,
	      71,
	      70,
	      67,
	      67,
	      81,
	      70
	    ],
	    "maps": [
	      48,
	      44,
	      42,
	      45,
	      43
	    ],
	    "consistency": 49,
	    "potential": 70,
	    "style": "Необычный темп и своевременные размены"
	  },
	  "ru": "Игровой SQWOZ BAB совмещает музыкальную деятельность с любительским Counter-Strike. Любит неожиданную смену темпа и совместные катки; прогресс зависит от практики стрельбы, согласованных разменов и свободных от студии дней. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровой SQWOZ BAB совмещает музыкальную деятельность с любительским Counter-Strike. Любит неожиданную смену темпа и совместные катки; прогресс зависит от практики стрельбы, согласованных разменов и свободных от студии дней. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, какой сегодня бит у раундов?",
	        "Привет, кто в стаку на вечер?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала тихо, потом ускоряемся вместе.",
	        "Держим размен, не сбиваем ритм."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, студия закончилась.",
	        "Залетаю, пока окно в расписании."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись трека, потом.",
	        "Пас, концерт на носу."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи, отвечу позже.",
	        "В студии, пока без каток."
	      ]
	    }
	  }
	},
	{
	  "name": "ЛСП",
	  "role": "RIFLER",
	  "base": 41,
	  "seed_elo": 1000,
	  "age": 36,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальный исполнитель",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.54,
	    "TRAIN": 0.7,
	    "TEAM": 0.64,
	    "AIM": 0.6,
	    "DM": 0.4,
	    "REST": 1.22,
	    "OTHER": 1.48
	  },
	  "media_traits": [
	    "RESERVED",
	    79,
	    46,
	    65
	  ],
	  "media_goal": [
	    "Освоить поздние раунды и стабильно выигрывать клатчи после работы",
	    "Освоить поздние раунды и стабильно выигрывать клатчи после работы"
	  ],
	  "legend_stats": {
	    "start": [
	      42,
	      40,
	      41,
	      38,
	      44,
	      49,
	      51,
	      43,
	      38,
	      48
	    ],
	    "caps": [
	      67,
	      64,
	      65,
	      62,
	      69,
	      75,
	      77,
	      68,
	      64,
	      74
	    ],
	    "maps": [
	      45,
	      40,
	      47,
	      38,
	      42
	    ],
	    "consistency": 51,
	    "potential": 70,
	    "style": "Выжидательные поздние выходы"
	  },
	  "ru": "В игровом мире ЛСП совмещает музыкальную работу с редкими вечерними катками. Предпочитает выжидать, внимательно читать позиции и подключаться к решающим моментам раунда. Прогресс зависит от свободного времени и регулярности разминки. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "В игровом мире ЛСП совмещает музыкальную работу с редкими вечерними катками. Предпочитает выжидать, внимательно читать позиции и подключаться к решающим моментам раунда. Прогресс зависит от свободного времени и регулярности разминки. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. На сегодня пара карт, без марафона.",
	        "Здорово, какой план на вечер?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не спешите, подожду ротацию.",
	        "Оставьте мне время на поздний выход."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, пока есть свободный вечер.",
	        "Сыграю пару, потом по делам."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, не получится.",
	        "Пас, лучше восстановиться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В студии, позже отвечу.",
	        "Занят музыкой, буду на связи потом."
	      ]
	    }
	  }
	},
	{
	  "name": "Oxxxymiron",
	  "role": "IGL",
	  "base": 44,
	  "seed_elo": 1150,
	  "age": 41,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальный исполнитель",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.64,
	    "TRAIN": 0.96,
	    "TEAM": 1.02,
	    "AIM": 0.48,
	    "DM": 0.4,
	    "REST": 1.12,
	    "OTHER": 1.4
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    88,
	    58,
	    79
	  ],
	  "media_goal": [
	    "Собрать тактический маппул и стать капитаном команды с собственной системой раундов",
	    "Собрать тактический маппул и стать капитаном команды с собственной системой раундов"
	  ],
	  "legend_stats": {
	    "start": [
	      38,
	      39,
	      36,
	      39,
	      43,
	      59,
	      55,
	      53,
	      60,
	      44
	    ],
	    "caps": [
	      61,
	      63,
	      59,
	      64,
	      67,
	      84,
	      78,
	      79,
	      85,
	      69
	    ],
	    "maps": [
	      46,
	      51,
	      43,
	      49,
	      40
	    ],
	    "consistency": 57,
	    "potential": 74,
	    "style": "Многоходовые коллы и чтение соперника"
	  },
	  "ru": "Игровая версия Oxxxymiron делает ставку на подготовленные планы, экономику и чтение соперника. Музыкальная занятость ограничивает количество матчей, поэтому персонаж стремится извлекать максимум из коротких игровых сессий. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровая версия Oxxxymiron делает ставку на подготовленные планы, экономику и чтение соперника. Музыкальная занятость ограничивает количество матчей, поэтому персонаж стремится извлекать максимум из коротких игровых сессий. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Сначала определим структуру игры.",
	        "Есть время на пару осмысленных карт."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Покажем давление на одной точке, затем решим.",
	        "Давайте проверим экономику перед закупом."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Согласен, если есть время разобрать карты.",
	        "Го, соберём роли заранее."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня рабочий день, перенесём.",
	        "Пас, без подготовки не хочу."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Работаю над материалом, отвечу позже.",
	        "На записи, не у компьютера."
	      ]
	    }
	  }
	},
	{
	  "name": "Баста",
	  "role": "IGL",
	  "base": 39,
	  "seed_elo": 850,
	  "age": 46,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальный исполнитель и продюсер",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.49,
	    "TRAIN": 0.6,
	    "TEAM": 1.05,
	    "AIM": 0.33,
	    "DM": 0.3,
	    "REST": 1.27,
	    "OTHER": 1.57
	  },
	  "media_traits": [
	    "LOYAL",
	    84,
	    90,
	    68
	  ],
	  "media_goal": [
	    "Собрать дружескую пятёрку и сыграть полный любительский сезон",
	    "Собрать дружескую пятёрку и сыграть полный любительский сезон"
	  ],
	  "legend_stats": {
	    "start": [
	      31,
	      32,
	      34,
	      32,
	      37,
	      48,
	      46,
	      45,
	      68,
	      40
	    ],
	    "caps": [
	      52,
	      54,
	      57,
	      54,
	      60,
	      72,
	      70,
	      69,
	      84,
	      64
	    ],
	    "maps": [
	      42,
	      45,
	      34,
	      37,
	      35
	    ],
	    "consistency": 48,
	    "potential": 65,
	    "style": "Спокойное руководство постоянным стаком"
	  },
	  "ru": "Баста в вымышленной карьере предпочитает постоянную команду и спокойную коммуникацию. Записи и выступления важнее гринда рейтинга, поэтому он ищет короткие, заранее согласованные игровые окна и постепенно развивает тактические навыки. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Баста в вымышленной карьере предпочитает постоянную команду и спокойную коммуникацию. Записи и выступления важнее гринда рейтинга, поэтому он ищет короткие, заранее согласованные игровые окна и постепенно развивает тактические навыки. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, братцы, все на месте?",
	        "Здорово, кто сегодня в пятёрке?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держимся вместе, не отдаём размены.",
	        "Не суетимся, играем по информации."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все собрались.",
	        "Хорошо, одну серию успею."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня выступление, перенесём.",
	        "Не успею, давайте в другой день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В студии, позже наберу.",
	        "Сейчас рабочая встреча, напишу потом."
	      ]
	    }
	  }
	},
	{
	  "name": "Кизару",
	  "role": "ENTRY",
	  "base": 48,
	  "seed_elo": 1350,
	  "age": 37,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкальный исполнитель",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.84,
	    "TRAIN": 0.73,
	    "TEAM": 0.58,
	    "AIM": 1.02,
	    "DM": 0.8,
	    "REST": 1.04,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "RESERVED",
	    55,
	    40,
	    82
	  ],
	  "media_goal": [
	    "Отточить первый контакт и научиться превращать индивидуальные фраги в командные победы",
	    "Отточить первый контакт и научиться превращать индивидуальные фраги в командные победы"
	  ],
	  "legend_stats": {
	    "start": [
	      54,
	      56,
	      47,
	      52,
	      49,
	      42,
	      44,
	      35,
	      39,
	      54
	    ],
	    "caps": [
	      78,
	      80,
	      70,
	      76,
	      73,
	      65,
	      67,
	      58,
	      64,
	      79
	    ],
	    "maps": [
	      55,
	      43,
	      45,
	      40,
	      48
	    ],
	    "consistency": 44,
	    "potential": 72,
	    "style": "Независимые быстрые первые контакты"
	  },
	  "ru": "В художественной игровой модели Кизару выбирает короткие интенсивные сессии, быстрые дуэли и независимый стиль. Чтобы выигрывать стабильнее, ему требуется отработать командные размены и учитывать график музыкальной работы. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "В художественной игровой модели Кизару выбирает короткие интенсивные сессии, быстрые дуэли и независимый стиль. Чтобы выигрывать стабильнее, ему требуется отработать командные размены и учитывать график музыкальной работы. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть время на катку.",
	        "Привет, какая карта?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я открою раунд, держите размен.",
	        "Сначала прогрею аим, потом в очередь."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если быстро соберёмся.",
	        "Залетаю на одну карту."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня студия, не выйдет.",
	        "Пас, нужно отдохнуть."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи, позже.",
	        "Сейчас занят проектом."
	      ]
	    }
	  }
	},
	{
	  "name": "Александр Пушной",
	  "role": "SUPPORT",
	  "base": 42,
	  "seed_elo": 1000,
	  "age": 51,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и телеведущий",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.62,
	    "TRAIN": 1.12,
	    "TEAM": 0.9,
	    "AIM": 0.78,
	    "DM": 0.51,
	    "REST": 1.22,
	    "OTHER": 1.32
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    85,
	    70
	  ],
	  "media_goal": [
	    "Освоить надёжные раскидки на пяти картах и найти собственный режим тренировок",
	    "Освоить надёжные раскидки на пяти картах и найти собственный режим тренировок"
	  ],
	  "legend_stats": {
	    "start": [
	      36,
	      39,
	      37,
	      40,
	      44,
	      54,
	      49,
	      61,
	      57,
	      38
	    ],
	    "caps": [
	      60,
	      64,
	      61,
	      66,
	      71,
	      79,
	      75,
	      84,
	      80,
	      64
	    ],
	    "maps": [
	      44,
	      51,
	      43,
	      50,
	      45
	    ],
	    "consistency": 58,
	    "potential": 72,
	    "style": "Экспериментальная раскидка и точные тайминги"
	  },
	  "ru": "Игровой Александр Пушной воспринимает Counter-Strike как набор задач, которые можно исследовать. Предпочитает упражнения с понятной обратной связью, нестандартные гранаты и проверенные командные решения. Рабочие съёмки оставляют ограниченное время на рейтинг. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровой Александр Пушной воспринимает Counter-Strike как набор задач, которые можно исследовать. Предпочитает упражнения с понятной обратной связью, нестандартные гранаты и проверенные командные решения. Рабочие съёмки оставляют ограниченное время на рейтинг. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Давайте проверим, как работает эта флешка.",
	        "Здорово, есть идея для разминки."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала опыт с гранатой, потом повторим в раунде.",
	        "Не меняйте сразу пять настроек, иначе не поймём эффект."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, после разминки буду готов.",
	        "С удовольствием, проверим раскидку вместе."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка, опыт отложим.",
	        "Пас, нужно закончить работу."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас репетиция, отвечу позже.",
	        "Проверяю оборудование, не в игре."
	      ]
	    }
	  }
	},
	{
	  "name": "Forsen",
	  "role": "RIFLER",
	  "base": 53,
	  "seed_elo": 1600,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Игровой стример",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.28,
	    "TRAIN": 1.02,
	    "TEAM": 0.58,
	    "AIM": 1.05,
	    "DM": 0.93,
	    "REST": 0.87,
	    "OTHER": 1.05
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    65,
	    38,
	    91
	  ],
	  "media_goal": [
	    "Побить личный рекорд ELO через устойчивую форму и самостоятельный гринд",
	    "Побить личный рекорд ELO через устойчивую форму и самостоятельный гринд"
	  ],
	  "legend_stats": {
	    "start": [
	      56,
	      55,
	      55,
	      51,
	      57,
	      52,
	      50,
	      43,
	      38,
	      60
	    ],
	    "caps": [
	      79,
	      77,
	      78,
	      73,
	      80,
	      74,
	      73,
	      65,
	      62,
	      83
	    ],
	    "maps": [
	      60,
	      55,
	      48,
	      50,
	      53
	    ],
	    "consistency": 56,
	    "potential": 76,
	    "style": "Соло-гринд и повторяемые дуэли"
	  },
	  "ru": "В вымышленной игровой версии Forsen предпочитает соло-очередь, повторяемые упражнения и долгосрочную борьбу за личный рекорд. Эфиры и необходимость восстановления ограничивают темп; серия поражений не даёт персонажу автоматического преимущества. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "В вымышленной игровой версии Forsen предпочитает соло-очередь, повторяемые упражнения и долгосрочную борьбу за личный рекорд. Эфиры и необходимость восстановления ограничивают темп; серия поражений не даёт персонажу автоматического преимущества. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Сегодня снова пробуем рейтинг.",
	        "Готов, посмотрим какая карта."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Один раунд за раз, не форсируйте.",
	        "Держу свою позицию, дайте информацию."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Ладно, сыграем одну вместе.",
	        "Го, если очередь уже готова."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня соло-сессия, в другой раз.",
	        "Пас, заканчиваю на сегодня."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас эфир другого формата.",
	        "После стрима посмотрю сообщения."
	      ]
	    }
	  }
	},
	{
	  "name": "3kliksphilip",
	  "role": "SUPPORT",
	  "base": 61,
	  "seed_elo": 2100,
	  "age": 37,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Автор видео о Counter-Strike",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.94,
	    "TRAIN": 1.35,
	    "TEAM": 1.04,
	    "AIM": 0.76,
	    "DM": 0.6,
	    "REST": 1.09,
	    "OTHER": 1.28
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    96,
	    67,
	    86
	  ],
	  "media_goal": [
	    "Развить универсальную систему раскидок и повысить стабильность на всех пяти картах",
	    "Развить универсальную систему раскидок и повысить стабильность на всех пяти картах"
	  ],
	  "legend_stats": {
	    "start": [
	      53,
	      51,
	      55,
	      56,
	      60,
	      71,
	      68,
	      77,
	      65,
	      55
	    ],
	    "caps": [
	      74,
	      72,
	      76,
	      78,
	      81,
	      89,
	      87,
	      94,
	      83,
	      77
	    ],
	    "maps": [
	      66,
	      69,
	      64,
	      73,
	      63
	    ],
	    "consistency": 72,
	    "potential": 81,
	    "style": "Исследование гранат, геометрии и экономики"
	  },
	  "ru": "3kliksphilip в игровой интерпретации изучает механику Counter-Strike, геометрию карт и варианты раскидок. Сильные стороны профиля — подготовка и понимание игры; механическое мастерство развивается через обычную практику и реальные результаты матчей. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "3kliksphilip в игровой интерпретации изучает механику Counter-Strike, геометрию карт и варианты раскидок. Сильные стороны профиля — подготовка и понимание игры; механическое мастерство развивается через обычную практику и реальные результаты матчей. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Есть интересная раскидка для этой карты.",
	        "Здорово, начнём с проверки таймингов?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Проверим дистанцию и момент броска.",
	        "Сначала обеспечим позицию, потом разыграем гранаты."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, заодно проверим связку.",
	        "Да, если состав готов к тренировке."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня записываю исследование, позже.",
	        "Пас, нужно закончить монтаж."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Изучаю механику карты, отвечу после.",
	        "Сейчас записываю материал."
	      ]
	    }
	  }
	},
	{
	  "name": "Jerma985",
	  "role": "RIFLER",
	  "base": 40,
	  "seed_elo": 950,
	  "age": 41,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный стример",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.64,
	    "TRAIN": 0.58,
	    "TEAM": 0.95,
	    "AIM": 0.61,
	    "DM": 0.42,
	    "REST": 1.2,
	    "OTHER": 1.53
	  },
	  "media_traits": [
	    "WARM",
	    72,
	    93,
	    61
	  ],
	  "media_goal": [
	    "Собрать команду для весёлого турнира и научиться закрывать раунды без потери концентрации",
	    "Собрать команду для весёлого турнира и научиться закрывать раунды без потери концентрации"
	  ],
	  "legend_stats": {
	    "start": [
	      38,
	      41,
	      37,
	      39,
	      40,
	      44,
	      42,
	      41,
	      61,
	      45
	    ],
	    "caps": [
	      62,
	      65,
	      61,
	      63,
	      64,
	      68,
	      67,
	      66,
	      83,
	      71
	    ],
	    "maps": [
	      43,
	      40,
	      36,
	      39,
	      37
	    ],
	    "consistency": 42,
	    "potential": 66,
	    "style": "Импровизация и нестандартная коммуникация"
	  },
	  "ru": "Игровой Jerma985 ориентирован на совместные развлекательные эфиры и необычные ситуации в матчах. Его персонаж старается поддерживать команду и не превращать шутки в потерянные раунды. Успех зависит от практики, концентрации и совместимости с партнёрами. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровой Jerma985 ориентирован на совместные развлекательные эфиры и необычные ситуации в матчах. Его персонаж старается поддерживать команду и не превращать шутки в потерянные раунды. Успех зависит от практики, концентрации и совместимости с партнёрами. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Надеюсь, это нормальная карта.",
	        "Здорово, сегодня без странных планов. Наверное."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Так, это был не план. Теперь сыграем нормально.",
	        "Окей, держим позицию, импровизация потом."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, это может быть весело.",
	        "Хорошо, зови остальных."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой формат эфира.",
	        "Пас, нужно закончить проект."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят съёмкой, позже.",
	        "На эфире, напишу после."
	      ]
	    }
	  }
	},
	{
	  "name": "Sodapoppin",
	  "role": "ENTRY",
	  "base": 53,
	  "seed_elo": 1600,
	  "age": 32,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Игровой стример",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.9,
	    "TRAIN": 0.73,
	    "TEAM": 0.85,
	    "AIM": 0.97,
	    "DM": 0.87,
	    "REST": 1.1,
	    "OTHER": 1.31
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    58,
	    72,
	    74
	  ],
	  "media_goal": [
	    "Вернуться к стабильному рейтингу после смены игровых интересов и улучшить первые размены",
	    "Вернуться к стабильному рейтингу после смены игровых интересов и улучшить первые размены"
	  ],
	  "legend_stats": {
	    "start": [
	      55,
	      59,
	      51,
	      55,
	      54,
	      46,
	      47,
	      42,
	      57,
	      52
	    ],
	    "caps": [
	      78,
	      81,
	      73,
	      78,
	      77,
	      68,
	      71,
	      65,
	      79,
	      75
	    ],
	    "maps": [
	      58,
	      51,
	      47,
	      46,
	      49
	    ],
	    "consistency": 49,
	    "potential": 75,
	    "style": "Взрывной темп и возвращения в рейтинг"
	  },
	  "ru": "Вымышленный Sodapoppin чередует Counter-Strike с другими игровыми форматами. Предпочитает активный темп и первые контакты; регулярность тренировок и текущие жизненные приоритеты определяют, насколько далеко продвинется его карьера. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Вымышленный Sodapoppin чередует Counter-Strike с другими игровыми форматами. Предпочитает активный темп и первые контакты; регулярность тренировок и текущие жизненные приоритеты определяют, насколько далеко продвинется его карьера. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, сегодня снова CS?",
	        "Здорово, есть стак на пару карт?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Первый контакт на мне, флешку дайте.",
	        "Давайте не повторять тот же выход."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, пока не переключился на другую игру.",
	        "Залетаю, если все готовы."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой игровой формат.",
	        "Пас, на сегодня хватит."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На стриме, потом отвечу.",
	        "Сейчас занят другой игрой."
	      ]
	    }
	  }
	},
	{
	  "name": "Disguised Toast",
	  "role": "IGL",
	  "base": 58,
	  "seed_elo": 1850,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Игровой стример и организатор контента",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.03,
	    "TRAIN": 1.12,
	    "TEAM": 1.28,
	    "AIM": 0.72,
	    "DM": 0.56,
	    "REST": 1.05,
	    "OTHER": 1.22
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    89,
	    84,
	    88
	  ],
	  "media_goal": [
	    "Выстроить постоянную пятёрку с гибкими ролями и выиграть сезонный командный турнир",
	    "Выстроить постоянную пятёрку с гибкими ролями и выиграть сезонный командный турнир"
	  ],
	  "legend_stats": {
	    "start": [
	      47,
	      49,
	      45,
	      48,
	      53,
	      73,
	      69,
	      66,
	      75,
	      59
	    ],
	    "caps": [
	      70,
	      73,
	      68,
	      71,
	      76,
	      91,
	      88,
	      87,
	      93,
	      81
	    ],
	    "maps": [
	      60,
	      64,
	      59,
	      63,
	      56
	    ],
	    "consistency": 69,
	    "potential": 82,
	    "style": "Командная стратегия и адаптация коллов"
	  },
	  "ru": "Игровой Disguised Toast развивает роль капитана через оценку рисков, распределение ресурсов и общение. Предпочитает заранее организованные командные сессии и меняет тактику по результатам матчей, не получая гарантированного успеха за медийность. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "Игровой Disguised Toast развивает роль капитана через оценку рисков, распределение ресурсов и общение. Предпочитает заранее организованные командные сессии и меняет тактику по результатам матчей, не получая гарантированного успеха за медийность. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, давайте сначала распределим роли.",
	        "Здорово, какой состав сегодня?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подождём информацию и поменяем план при необходимости.",
	        "Не расходуем весь ресурс в первые двадцать секунд."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если есть время сыграть командой.",
	        "Да, соберите пятёрку, обсудим роли."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой командный проект.",
	        "Пас, расписание уже заполнено."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи совместного эфира, позже.",
	        "Сейчас координирую проект, отвечу потом."
	      ]
	    }
	  }
	},
	{
	  "name": "Travis Scott",
	  "role": "ENTRY",
	  "base": 53,
	  "seed_elo": 1500,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.82,
	    "TEAM": 0.79,
	    "AIM": 1.04,
	    "DM": 0.83,
	    "REST": 1.12,
	    "OTHER": 1.56
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    48,
	    72,
	    84
	  ],
	  "media_goal": [
	    "Отработать быстрые выходы и выиграть медийный кубок без потери командной дисциплины",
	    "Master fast entries and win a creator cup without sacrificing team discipline."
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      61,
	      51,
	      60,
	      54,
	      46,
	      45,
	      43,
	      53,
	      56
	    ],
	    "caps": [
	      79,
	      83,
	      74,
	      81,
	      76,
	      68,
	      67,
	      65,
	      75,
	      78
	    ],
	    "maps": [
	      59,
	      47,
	      51,
	      45,
	      53
	    ],
	    "consistency": 49,
	    "potential": 76,
	    "style": "Взрывной первый контакт и быстрые размены"
	  },
	  "ru": "В игровом мире Travis Scott совмещает музыкальные проекты и выступления с короткими соревновательными сессиями. Его специализация — первый контакт под поддержкой команды. Успех требует практики, грамотных разменов и восстановления между занятыми днями. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "In the fictional game world, Travis Scott balances music projects and performances with short competitive sessions. His entry role rewards coordinated flashes and trades, while practice and recovery govern his development. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть время на пару быстрых карт?",
	        "Привет, кто сегодня кидает флешки?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я открываю точку, не забудьте размен.",
	        "Поменяем темп, сначала проверим их позицию."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю, до студии есть окно.",
	        "Го, если стак уже готов."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня выступление, катка в другой день.",
	        "Пас, нужно восстановиться после работы."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На репетиции, позже буду на связи.",
	        "Сейчас готовлю шоу, напишу после."
	      ]
	    }
	  }
	},
	{
	  "name": "Post Malone",
	  "role": "RIFLER",
	  "base": 51,
	  "seed_elo": 1350,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.88,
	    "TRAIN": 0.8,
	    "TEAM": 0.95,
	    "AIM": 0.7,
	    "DM": 0.64,
	    "REST": 1.15,
	    "OTHER": 1.46
	  },
	  "media_traits": [
	    "WARM",
	    85,
	    86,
	    67
	  ],
	  "media_goal": [
	    "Собрать дружеский стак и побить личный рекорд рейтинга регулярной игрой",
	    "Build a friendly stack and beat his personal rating record through regular play."
	  ],
	  "legend_stats": {
	    "start": [
	      53,
	      48,
	      54,
	      48,
	      55,
	      50,
	      53,
	      47,
	      62,
	      54
	    ],
	    "caps": [
	      75,
	      70,
	      78,
	      69,
	      76,
	      73,
	      75,
	      70,
	      83,
	      77
	    ],
	    "maps": [
	      53,
	      56,
	      46,
	      48,
	      47
	    ],
	    "consistency": 59,
	    "potential": 75,
	    "style": "Спокойные размены и надёжный контроль зоны"
	  },
	  "ru": "Игровой Post Malone предпочитает спокойные совместные сессии после музыкальной работы. Развивает точность автоматического оружия и надёжные размены; важную роль в его карьере играют постоянные партнёры и отдых. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Post Malone prefers relaxed group sessions after music work. He develops rifle accuracy and dependable trades, with regular teammates and recovery shaping his competitive career. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здорово, как насчёт спокойной катки?",
	        "Привет! Есть место в дружеском стаку?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держим размены и не спешим.",
	        "Я прикрою проход, играйте от информации."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Конечно, давайте сыграем пару карт.",
	        "Го, с вами приятно играть."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, попробуем завтра.",
	        "Пока отдохну, спасибо за приглашение."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Работаю над музыкой, отвечу позже.",
	        "На репетиции, вернусь к компьютеру потом."
	      ]
	    }
	  }
	},
	{
	  "name": "Playboi Carti",
	  "role": "ENTRY",
	  "base": 47,
	  "seed_elo": 1200,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.69,
	    "TRAIN": 0.73,
	    "TEAM": 0.64,
	    "AIM": 1.07,
	    "DM": 0.92,
	    "REST": 1.2,
	    "OTHER": 1.63
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    41,
	    57,
	    79
	  ],
	  "media_goal": [
	    "Превратить неожиданные выходы в стабильный энтри-импакт на пяти картах",
	    "Turn unexpected peeks into consistent entry impact across five maps."
	  ],
	  "legend_stats": {
	    "start": [
	      52,
	      58,
	      47,
	      57,
	      49,
	      39,
	      42,
	      37,
	      44,
	      51
	    ],
	    "caps": [
	      76,
	      81,
	      70,
	      80,
	      73,
	      64,
	      67,
	      62,
	      68,
	      77
	    ],
	    "maps": [
	      55,
	      43,
	      47,
	      39,
	      50
	    ],
	    "consistency": 41,
	    "potential": 73,
	    "style": "Резкие смены темпа и нестандартные пики"
	  },
	  "ru": "В вымышленной карьере Playboi Carti играет короткими энергичными сериями между творческими проектами. Предпочитает неожиданный темп, но развивает дисциплину и согласование выходов с партнёрами; результат зависит от реальной игровой прогрессии. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Playboi Carti plays energetic short sessions around creative projects. Unpredictable tempo is his preferred style, but disciplined coordination and practice determine actual match performance. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "На связи. Что по карте?",
	        "Го, если готовы менять темп."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сделаю первый пик, нужна флешка.",
	        "Не повторяем тот же выход, попробуем другой."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Окей, кидай инвайт.",
	        "Есть короткое окно, залетаю."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня студия, не получится.",
	        "Не сейчас, сыграем в свободный день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи, потом появлюсь.",
	        "Сейчас музыкальный проект, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "The Weeknd",
	  "role": "AWP",
	  "base": 55,
	  "seed_elo": 1650,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.71,
	    "TRAIN": 0.96,
	    "TEAM": 0.76,
	    "AIM": 0.94,
	    "DM": 0.59,
	    "REST": 1.2,
	    "OTHER": 1.58
	  },
	  "media_traits": [
	    "RESERVED",
	    88,
	    52,
	    80
	  ],
	  "media_goal": [
	    "Развить снайперскую стабильность и выиграть решающие раунды на разных картах",
	    "Develop consistent sniping and close decisive rounds on different maps."
	  ],
	  "legend_stats": {
	    "start": [
	      59,
	      57,
	      39,
	      49,
	      62,
	      58,
	      63,
	      46,
	      48,
	      61
	    ],
	    "caps": [
	      82,
	      79,
	      61,
	      71,
	      84,
	      81,
	      85,
	      68,
	      70,
	      84
	    ],
	    "maps": [
	      58,
	      54,
	      49,
	      57,
	      51
	    ],
	    "consistency": 64,
	    "potential": 79,
	    "style": "Выдержка, контроль углов и поздние клатчи"
	  },
	  "ru": "Игровой The Weeknd совмещает концерты и студийные сессии с размеренной карьерой снайпера. Предпочитает удерживать углы и действовать после сбора информации. Его форма меняется с тренировками, нагрузкой и результатами матчей. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional The Weeknd balances concerts and studio sessions with a measured sniping career. He prefers holding angles and acting on information; form responds to practice, workload and match results. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Какой план на карту?",
	        "На связи, если нужен снайпер."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я держу длинный угол, не торопитесь.",
	        "Сначала соберём информацию, потом решим."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов сыграть одну серию.",
	        "Принимаю, есть время на разминку."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня концерт, перенесём.",
	        "Пас, расписание уже заполнено."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас репетиция, отвечу позже.",
	        "В студии, буду свободен после записи."
	      ]
	    }
	  }
	},
	{
	  "name": "Drake",
	  "role": "IGL",
	  "base": 54,
	  "seed_elo": 1550,
	  "age": 39,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.83,
	    "TRAIN": 0.81,
	    "TEAM": 1.17,
	    "AIM": 0.58,
	    "DM": 0.47,
	    "REST": 1.12,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    74,
	    90,
	    88
	  ],
	  "media_goal": [
	    "Построить постоянную пятёрку и провести её через полный сезон командных соревнований",
	    "Build a regular five-player roster and lead it through a full competitive season."
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      45,
	      47,
	      45,
	      50,
	      63,
	      58,
	      61,
	      72,
	      53
	    ],
	    "caps": [
	      69,
	      67,
	      71,
	      68,
	      73,
	      85,
	      81,
	      83,
	      91,
	      77
	    ],
	    "maps": [
	      56,
	      59,
	      50,
	      52,
	      49
	    ],
	    "consistency": 57,
	    "potential": 80,
	    "style": "Организация стака и гибкое управление экономикой"
	  },
	  "ru": "В игровом мире Drake старается организовать постоянный состав, распределить роли и управлять командным ресурсом. Музыкальные обязательства ограничивают доступность; соревновательный успех зависит от сыгранности, подготовки и результатов, а не известности. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "In the fictional game world, Drake seeks to organize a regular roster, assign roles and manage team resources. Music commitments limit availability, and success depends on preparation and results rather than fame. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто сегодня в пятёрке?",
	        "Здорово, давай согласуем роли."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Считаем экономику, не форсируем без плана.",
	        "Если они меняют темп, перестраиваем коллы."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, соберите полный состав.",
	        "Да, есть окно для командной игры."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня работа над проектом, не успею.",
	        "Пас, договоримся на следующий свободный день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На студийной сессии, отвечу потом.",
	        "Занят организацией выступления, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "21 Savage",
	  "role": "SUPPORT",
	  "base": 52,
	  "seed_elo": 1450,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.74,
	    "TRAIN": 0.91,
	    "TEAM": 1,
	    "AIM": 0.68,
	    "DM": 0.63,
	    "REST": 1.14,
	    "OTHER": 1.5
	  },
	  "media_traits": [
	    "CALM",
	    92,
	    54,
	    74
	  ],
	  "media_goal": [
	    "Стать стабильным якорем команды и увеличить вклад гранатами и разменами",
	    "Become a dependable anchor and improve utility and trade contribution."
	  ],
	  "legend_stats": {
	    "start": [
	      48,
	      50,
	      49,
	      46,
	      53,
	      57,
	      60,
	      64,
	      57,
	      55
	    ],
	    "caps": [
	      71,
	      73,
	      73,
	      69,
	      76,
	      80,
	      83,
	      86,
	      78,
	      78
	    ],
	    "maps": [
	      50,
	      57,
	      53,
	      51,
	      49
	    ],
	    "consistency": 67,
	    "potential": 77,
	    "style": "Надёжная опора, утилити и удержание позиции"
	  },
	  "ru": "Вымышленный 21 Savage специализируется на поддержке, удержании позиции и полезной раскидке. Предпочитает короткие точные коммуникации, а график музыкальной работы оставляет ограниченное время на соревнования. Рост определяется системной практикой. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional 21 Savage specializes in support, anchoring and utility. Concise communication suits this game character, and music work limits competition time. Systematic practice drives development. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Скажи роль, сыграем.",
	        "На связи, какой план?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я держу точку, гранаты оставлю на ретейк.",
	        "Подожди размен, не выходи один."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, отправляй приглашение.",
	        "Окей, сыграем вместе."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, не смогу.",
	        "Пас, сегодня день без рейтинга."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас работа в студии.",
	        "Позже, пока занят музыкой."
	      ]
	    }
	  }
	},
	{
	  "name": "Kendrick Lamar",
	  "role": "IGL",
	  "base": 58,
	  "seed_elo": 1750,
	  "age": 38,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.75,
	    "TRAIN": 1.1,
	    "TEAM": 1.14,
	    "AIM": 0.66,
	    "DM": 0.48,
	    "REST": 1.16,
	    "OTHER": 1.55
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    94,
	    72,
	    92
	  ],
	  "media_goal": [
	    "Разработать гибкий маппул и выигрывать серии за счёт тактических перестроений",
	    "Develop a flexible map pool and win series through tactical adjustments."
	  ],
	  "legend_stats": {
	    "start": [
	      47,
	      49,
	      48,
	      45,
	      54,
	      70,
	      65,
	      66,
	      73,
	      59
	    ],
	    "caps": [
	      71,
	      72,
	      71,
	      69,
	      77,
	      91,
	      87,
	      89,
	      93,
	      82
	    ],
	    "maps": [
	      59,
	      62,
	      56,
	      63,
	      54
	    ],
	    "consistency": 72,
	    "potential": 82,
	    "style": "Чтение раунда, адаптивные коллы и контроль ресурсов"
	  },
	  "ru": "Игровой Kendrick Lamar развивает тактическую роль через анализ демо, распределение ресурсов и чтение соперников. Выступления и работа над музыкой ограничивают расписание. Карьера зависит от тренировок, командной химии и матчей без сюжетной гарантии победы. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Kendrick Lamar develops tactical leadership through demo review, resource allocation and reading opponents. Performances and music work constrain his schedule. Training, team chemistry and match results shape his career. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, начнём с плана на карту.",
	        "Здорово. Какие роли закрыты?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Посмотрим, что они показали, и поменяем схему.",
	        "Берегите гранаты до момента, когда они нужны."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, если есть время разобрать карты.",
	        "Принимаю, распределим роли заранее."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня работа над музыкой, перенесём.",
	        "Не успею полноценно сыграть, пас."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят записью, позже на связи.",
	        "На репетиции, отвечу когда освобожусь."
	      ]
	    }
	  }
	},
	{
	  "name": "Александр Невский",
	  "role": "IGL",
	  "base": 40,
	  "seed_elo": 850,
	  "age": 52,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Актёр и продюсер",
	  "occupation_label_en": "Actor and producer",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.65,
	    "TRAIN": 0.78,
	    "TEAM": 0.96,
	    "AIM": 0.46,
	    "DM": 0.39,
	    "REST": 1.15,
	    "OTHER": 1.39
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    82,
	    83,
	    74
	  ],
	  "media_goal": [
	    "Выиграть любительский кубок со своей постоянной пятёркой",
	    "Win an amateur cup with a regular five-player roster."
	  ],
	  "legend_stats": {
	    "start": [
	      33,
	      31,
	      34,
	      32,
	      39,
	      50,
	      45,
	      43,
	      65,
	      41
	    ],
	    "caps": [
	      55,
	      52,
	      55,
	      54,
	      60,
	      74,
	      68,
	      65,
	      81,
	      66
	    ],
	    "maps": [
	      39,
	      42,
	      37,
	      44,
	      35
	    ],
	    "consistency": 46,
	    "potential": 65,
	    "style": "Уверенные коллы и спокойная экономическая игра"
	  },
	  "ru": "Игровой Невский совмещает съёмки и работу над проектами с любительской карьерой капитана. Даже неудачные серии не мешают ему искать новые командные решения. Его сильная сторона — коммуникация, а точность требует практики. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Nevsky combines production work with an amateur captain's career. Setbacks encourage new team plans; communication is his strength while aim needs practice. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Абсолютно готов обсудить план.",
	        "Привет, уверенность есть, теперь нужна разминка."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала закуп, потом уверенный выход.",
	        "Сыграем спокойно, без паники."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Принимаю, соберём полноценную пятёрку.",
	        "Да, если успеем до съёмок."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмочный день, перенесём.",
	        "Пас, завтра продолжим подготовку."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На съёмочной площадке, позже на связи.",
	        "Сейчас работаю над проектом."
	      ]
	    }
	  }
	},
	{
	  "name": "Хасбик",
	  "role": "SUPPORT",
	  "base": 32,
	  "seed_elo": 650,
	  "age": 23,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный блогер",
	  "occupation_label_en": "Entertainment creator",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.65,
	    "TEAM": 0.9,
	    "AIM": 0.63,
	    "DM": 0.54,
	    "REST": 1.13,
	    "OTHER": 1.37
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    52,
	    86,
	    67
	  ],
	  "media_goal": [
	    "Освоить поддержку на всех картах и найти надёжного напарника",
	    "Learn support on every map and find a reliable teammate."
	  ],
	  "legend_stats": {
	    "start": [
	      30,
	      35,
	      28,
	      30,
	      31,
	      33,
	      37,
	      40,
	      52,
	      34
	    ],
	    "caps": [
	      58,
	      65,
	      55,
	      56,
	      60,
	      62,
	      68,
	      72,
	      76,
	      66
	    ],
	    "maps": [
	      33,
	      36,
	      29,
	      30,
	      32
	    ],
	    "consistency": 36,
	    "potential": 62,
	    "style": "Быстрая коммуникация и помощь на выходе"
	  },
	  "ru": "Игровой Хасбик участвует в коротких любительских сессиях между съёмками. Яркие реакции сочетаются с желанием научиться командной поддержке и полезной раскидке, а прогресс зависит от практики. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Hasbik joins short amateur sessions between shoots. Expressive reactions accompany a goal of learning support and useful utility; practice determines progress. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто сегодня играет?",
	        "Здорово, какую карту берём?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я с флешкой, скажи когда кидать.",
	        "Не оставляй меня одного на точке."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, давай одну хорошую катку.",
	        "Принимаю, зови остальных."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят съёмкой, не успею.",
	        "Пас, хочу отдохнуть."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Снимаю ролик, позже отвечу.",
	        "Сейчас не за компьютером."
	      ]
	    }
	  }
	},
	{
	  "name": "Евгений Понасенков",
	  "role": "IGL",
	  "base": 47,
	  "seed_elo": 1300,
	  "age": 44,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Публицист и ведущий",
	  "occupation_label_en": "Writer and presenter",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 1.07,
	    "TEAM": 1.02,
	    "AIM": 0.52,
	    "DM": 0.45,
	    "REST": 1.15,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    56,
	    87
	  ],
	  "media_goal": [
	    "Выиграть серию на трёх картах за счёт тактических решений",
	    "Win a three-map series through tactical adjustments."
	  ],
	  "legend_stats": {
	    "start": [
	      38,
	      36,
	      39,
	      35,
	      43,
	      64,
	      58,
	      57,
	      66,
	      48
	    ],
	    "caps": [
	      60,
	      57,
	      63,
	      59,
	      68,
	      87,
	      82,
	      82,
	      88,
	      74
	    ],
	    "maps": [
	      46,
	      54,
	      49,
	      53,
	      45
	    ],
	    "consistency": 59,
	    "potential": 75,
	    "style": "Чтение соперника и тактическая перестройка"
	  },
	  "ru": "Вымышленный Понасенков подходит к матчам как к интеллектуальному состязанию. Он предпочитает разбирать чужие решения, объяснять собственные коллы и менять тактику по ходу карты, совмещая игры с подготовкой выступлений. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Ponasenkov treats matches as intellectual contests. He reviews opponents, explains calls and adapts tactics while preparing his own public appearances. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Добрый день. Начнём с анализа.",
	        "Приветствую, кто подготовил план?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Переиграем их за счёт информации.",
	        "Не повторяйте схему, которую они прочитали."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Согласен, распределим роли заранее.",
	        "Принимаю, если разберём карты."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня готовлю выступление.",
	        "Пас, нужен полноценный разбор."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Занят текстом, отвечу позже.",
	        "Сейчас запись программы."
	      ]
	    }
	  }
	},
	{
	  "name": "Никита Литвинков",
	  "role": "SUPPORT",
	  "base": 28,
	  "seed_elo": 500,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный блогер",
	  "occupation_label_en": "Entertainment creator",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.55,
	    "TRAIN": 0.91,
	    "TEAM": 0.85,
	    "AIM": 0.58,
	    "DM": 0.52,
	    "REST": 1.29,
	    "OTHER": 1.17
	  },
	  "media_traits": [
	    "WARM",
	    80,
	    72,
	    58
	  ],
	  "media_goal": [
	    "Подняться с новичка до уверенного пятого уровня FACEIT",
	    "Grow from beginner to a confident FACEIT level five player."
	  ],
	  "legend_stats": {
	    "start": [
	      24,
	      27,
	      24,
	      28,
	      28,
	      31,
	      32,
	      37,
	      46,
	      26
	    ],
	    "caps": [
	      52,
	      56,
	      52,
	      57,
	      57,
	      61,
	      64,
	      70,
	      73,
	      58
	    ],
	    "maps": [
	      28,
	      31,
	      26,
	      25,
	      27
	    ],
	    "consistency": 33,
	    "potential": 59,
	    "style": "Неторопливое освоение гранат"
	  },
	  "ru": "Игровой Литвинков начинает с небольшого рейтинга и учится простым разменам, гранатам и маршрутам. Предпочитает короткие спокойные сессии, постепенно расширяя маппул и приобретая опыт вместе с командой. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Litvinkov starts at a low rating and learns basic trades, utility and routes. Short relaxed sessions help him gradually expand his map pool and gain team experience. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что у нас по карте?",
	        "Здорово, я ещё учусь."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Мне бы сначала гранаты освоить.",
	        "Давайте вместе, без спешки."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если поможете с позициями.",
	        "Да, сыграю пару раундов разминки."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня пас, завтра попробуем.",
	        "Пока хочу потренироваться отдельно."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Отошёл по делам, позже напишу.",
	        "Сейчас занят, вернусь вечером."
	      ]
	    }
	  }
	},
	{
	  "name": "Александр Пистолетов",
	  "role": "RIFLER",
	  "base": 35,
	  "seed_elo": 750,
	  "age": 56,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.55,
	    "TRAIN": 0.64,
	    "TEAM": 0.85,
	    "AIM": 0.59,
	    "DM": 0.45,
	    "REST": 1.22,
	    "OTHER": 1.53
	  },
	  "media_traits": [
	    "WARM",
	    71,
	    88,
	    59
	  ],
	  "media_goal": [
	    "Собрать дружеский стак и сыграть первый медийный турнир",
	    "Form a friendly squad and play a first creator tournament."
	  ],
	  "legend_stats": {
	    "start": [
	      34,
	      32,
	      36,
	      35,
	      37,
	      35,
	      37,
	      33,
	      58,
	      38
	    ],
	    "caps": [
	      58,
	      56,
	      61,
	      60,
	      61,
	      60,
	      64,
	      59,
	      79,
	      63
	    ],
	    "maps": [
	      38,
	      36,
	      32,
	      35,
	      34
	    ],
	    "consistency": 40,
	    "potential": 62,
	    "style": "Размены и нестандартные командные идеи"
	  },
	  "ru": "В игровой версии Пистолетов чередует музыкальную работу с дружескими матчами. Предпочитает держаться рядом с командой, искать необычные решения и развивать стрельбу без обязательного стремления в профессиональную сцену. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Pistoletov alternates music work with friendly matches. He focuses on staying near teammates, unusual solutions and improving aim without a guaranteed professional career. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, команда, куда сегодня плывём?",
	        "На связи, капитан уже есть?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держимся вместе, не теряем строй.",
	        "Я рядом, готов на размен."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если есть время до студии.",
	        "Принимаю, собираем экипаж."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня репетиция, перенесём.",
	        "Пас, концертные дела."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи музыки, позже.",
	        "Сейчас репетирую."
	      ]
	    }
	  }
	},
	{
	  "name": "Бэбэй",
	  "role": "RIFLER",
	  "base": 56,
	  "seed_elo": 1750,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стример и видеоблогер",
	  "occupation_label_en": "Streamer and video creator",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.32,
	    "TRAIN": 1.03,
	    "TEAM": 0.82,
	    "AIM": 1.07,
	    "DM": 0.92,
	    "REST": 0.89,
	    "OTHER": 1.16
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    65,
	    64,
	    86
	  ],
	  "media_goal": [
	    "Закрепиться выше 2000 ELO без искусственных бонусов",
	    "Establish a rating above 2000 ELO without artificial boosts."
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      60,
	      57,
	      54,
	      60,
	      54,
	      55,
	      46,
	      55,
	      60
	    ],
	    "caps": [
	      79,
	      82,
	      79,
	      75,
	      82,
	      76,
	      78,
	      68,
	      76,
	      82
	    ],
	    "maps": [
	      59,
	      54,
	      50,
	      52,
	      55
	    ],
	    "consistency": 57,
	    "potential": 78,
	    "style": "Самостоятельный гринд и точные размены"
	  },
	  "ru": "Вымышленный Бэбэй совмещает стримы с длительными соревновательными сериями. Делает ставку на самостоятельную стрельбу, размены и анализ ошибок, однако накопленная усталость ограничивает качество игры. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Bebey combines streams with long competitive sessions. Aim, trades and reviewing mistakes drive progress, while accumulated fatigue can reduce performance. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть стак на пару карт?",
	        "Привет, какой сегодня пул?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давай без соло-пиков, играем трейд.",
	        "Ещё раз разберём этот выход."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю, если слот свободен.",
	        "Го, я уже размялся."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня закончил серию, пас.",
	        "Перенесём, надо восстановиться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В эфире другой игры, позже.",
	        "Сейчас разбираю матч."
	      ]
	    }
	  }
	},
	{
	  "name": "Богдан Лисевский",
	  "role": "SUPPORT",
	  "base": 39,
	  "seed_elo": 950,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Комик и ведущий",
	  "occupation_label_en": "Comedian and presenter",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.63,
	    "TRAIN": 0.76,
	    "TEAM": 0.98,
	    "AIM": 0.46,
	    "DM": 0.38,
	    "REST": 1.19,
	    "OTHER": 1.37
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    74,
	    65
	  ],
	  "media_goal": [
	    "Создать сыгранный дуэт и освоить ретейки с утилити",
	    "Build a coordinated duo and master utility-based retakes."
	  ],
	  "legend_stats": {
	    "start": [
	      34,
	      36,
	      33,
	      35,
	      40,
	      49,
	      44,
	      48,
	      59,
	      39
	    ],
	    "caps": [
	      58,
	      60,
	      57,
	      60,
	      65,
	      72,
	      69,
	      75,
	      81,
	      63
	    ],
	    "maps": [
	      39,
	      45,
	      41,
	      38,
	      42
	    ],
	    "consistency": 48,
	    "potential": 67,
	    "style": "Спокойное удержание и неожиданные коллы"
	  },
	  "ru": "Игровой Лисевский переносит спокойную комедийную подачу в командные диалоги. Он выбирает поддерживающую роль, задаёт необычные вопросы о тактике и совершенствует удержание позиции между съёмками. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Lisevskiy brings understated comedy to team dialogue. He chooses support, asks unusual tactical questions and practices holding positions between shoots. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. А у нашего плана есть план?",
	        "Здравствуйте, вопрос по закупу имеется."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Если все пошли на А, кто разговаривает с Б?",
	        "Подожду гранату, потом уже будем драматизировать."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Да, мне подходит эта идея.",
	        "Принимаю, проверим гипотезу в матче."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка, гипотезу отложим.",
	        "Пас, сегодня без экспериментов."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Записываю интервью, позже отвечу.",
	        "Сейчас занят вопросами вне игры."
	      ]
	    }
	  }
	},
	{
	  "name": "Денис Дорохов",
	  "role": "ENTRY",
	  "base": 42,
	  "seed_elo": 1000,
	  "age": 39,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Комик и актёр",
	  "occupation_label_en": "Comedian and actor",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.79,
	    "TRAIN": 0.78,
	    "TEAM": 1.08,
	    "AIM": 0.82,
	    "DM": 0.65,
	    "REST": 1.12,
	    "OTHER": 1.38
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    66,
	    94,
	    75
	  ],
	  "media_goal": [
	    "Научиться открывать раунды под флешки и выйти в плей-офф кубка",
	    "Learn flash-assisted openings and reach a cup playoff."
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      46,
	      39,
	      45,
	      43,
	      38,
	      40,
	      37,
	      61,
	      45
	    ],
	    "caps": [
	      66,
	      72,
	      64,
	      70,
	      66,
	      62,
	      64,
	      60,
	      83,
	      70
	    ],
	    "maps": [
	      45,
	      40,
	      37,
	      41,
	      38
	    ],
	    "consistency": 45,
	    "potential": 69,
	    "style": "Энергичный энтри и командная импровизация"
	  },
	  "ru": "Игровой Дорохов совмещает выступления с активными командными катками. Его персонаж любит быстрые разыгровки и импровизацию, но развивается лучше всего при согласованных флешках и дисциплинированных разменах. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Dorokhov combines shows with energetic team matches. Fast plays and improvisation are his style, but coordinated flashes and disciplined trades improve his results. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, ну что, устраиваем шоу?",
	        "Здорово, кто прикроет первый выход?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Флешку кинь, я начинаю номер.",
	        "Не бежим все сразу, это не массовка."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все на связи.",
	        "Залетаю, давайте сыграемся."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня выступление, пас.",
	        "Перенесём, надо выспаться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На репетиции, позже буду.",
	        "Сейчас снимаем номер."
	      ]
	    }
	  }
	},
	{
	  "name": "Никита Джигурда",
	  "role": "IGL",
	  "base": 31,
	  "seed_elo": 600,
	  "age": 64,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Актёр и шоумен",
	  "occupation_label_en": "Actor and showman",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.47,
	    "TRAIN": 0.53,
	    "TEAM": 0.88,
	    "AIM": 0.4,
	    "DM": 0.32,
	    "REST": 1.32,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    40,
	    91,
	    60
	  ],
	  "media_goal": [
	    "Доиграть любительский сезон с постоянной командой",
	    "Finish an amateur season with a regular team."
	  ],
	  "legend_stats": {
	    "start": [
	      27,
	      25,
	      28,
	      29,
	      31,
	      39,
	      35,
	      33,
	      63,
	      34
	    ],
	    "caps": [
	      48,
	      46,
	      50,
	      51,
	      55,
	      64,
	      60,
	      57,
	      79,
	      60
	    ],
	    "maps": [
	      31,
	      34,
	      30,
	      32,
	      29
	    ],
	    "consistency": 31,
	    "potential": 58,
	    "style": "Выразительные коллы и командная мотивация"
	  },
	  "ru": "В игровой интерпретации Джигурда приходит в командные матчи ради общения и редких ярких раундов. Совмещает выступления с небольшими игровыми сессиями, постепенно обучаясь экономике, позициям и точным коллам. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Dzhigurda joins team matches for communication and memorable rounds. Shows alternate with short sessions as he learns economy, positions and precise calls. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Приветствую команду! Готовы?",
	        "Здорово, какой у нас план?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Соберёмся, сыграем этот раунд вместе!",
	        "Не шумим на инфе, слушаем друг друга."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Принимаю вызов, если есть время.",
	        "Го, соберём весь состав."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня выступление, перенесём.",
	        "Пас, отдых тоже нужен."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на сценической репетиции.",
	        "Занят работой, позже на связи."
	      ]
	    }
	  }
	},
	{
	  "name": "Exile",
	  "role": "RIFLER",
	  "base": 54,
	  "seed_elo": 1650,
	  "age": 28,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Блогер и музыкант",
	  "occupation_label_en": "Creator and musician",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 1,
	    "TRAIN": 0.91,
	    "TEAM": 1.22,
	    "AIM": 0.84,
	    "DM": 0.72,
	    "REST": 1.07,
	    "OTHER": 1.43
	  },
	  "media_traits": [
	    "LOYAL",
	    77,
	    91,
	    85
	  ],
	  "media_goal": [
	    "Собрать постоянный стак с авторами контента и выиграть LAN",
	    "Form a stable creator squad and win a LAN event."
	  ],
	  "legend_stats": {
	    "start": [
	      55,
	      54,
	      56,
	      54,
	      57,
	      51,
	      54,
	      50,
	      64,
	      53
	    ],
	    "caps": [
	      76,
	      77,
	      78,
	      75,
	      79,
	      73,
	      77,
	      73,
	      85,
	      76
	    ],
	    "maps": [
	      57,
	      53,
	      51,
	      49,
	      54
	    ],
	    "consistency": 59,
	    "potential": 77,
	    "style": "Сыгранные размены и медийные соревнования"
	  },
	  "ru": "Игровой Exile совмещает музыкальные проекты, съёмки и соревновательную игру. Предпочитает постоянную команду и совместные эфиры, развивает размены и маппул; расписание работы влияет на доступность для матчей. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Exile balances music projects, shoots and competition. A regular squad and collaborative streams suit him; trades, map practice and work commitments shape his availability. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, кто свободен на стак?",
	        "Привет, собираемся после записи?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте на разменах, вместе проще.",
	        "Проверим раскидку до очереди."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, зови ребят.",
	        "Принимаю, если хватит времени на серию."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка и музыка, пас.",
	        "Давай после записи проекта."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В студии, позже отвечу.",
	        "Сейчас на коллаборации."
	      ]
	    }
	  }
	},
	{
	  "name": "Стас Барецкий",
	  "role": "IGL",
	  "base": 30,
	  "seed_elo": 500,
	  "age": 54,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Шоумен",
	  "occupation_label_en": "Showman",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.46,
	    "TRAIN": 0.34,
	    "TEAM": 0.76,
	    "AIM": 0.32,
	    "DM": 0.28,
	    "REST": 1.35,
	    "OTHER": 1.46
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    38,
	    88,
	    49
	  ],
	  "media_goal": [
	    "Собрать стак в духе старого компьютерного клуба и выиграть первую серию",
	    "Build an old-school LAN squad and win its first series."
	  ],
	  "legend_stats": {
	    "start": [
	      24,
	      22,
	      26,
	      23,
	      27,
	      34,
	      32,
	      28,
	      58,
	      29
	    ],
	    "caps": [
	      46,
	      43,
	      48,
	      44,
	      49,
	      59,
	      56,
	      52,
	      75,
	      53
	    ],
	    "maps": [
	      28,
	      32,
	      25,
	      24,
	      27
	    ],
	    "consistency": 34,
	    "potential": 55,
	    "style": "Громкие коллы и импровизация"
	  },
	  "ru": "Игровой Барецкий предпочитает редкие дружеские катки и яркие командные коллы. Слабая механика компенсируется коммуникацией, но рейтинг зависит от регулярной практики и свободного времени. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Baretsky enjoys occasional matches with friends and expressive calls. Communication is his strength, while mechanical improvement depends on practice and free time. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, кто тут за старшего?",
	        "Ну что, клуб собрался?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте закупимся по уму, потом шуметь будем.",
	        "Не разбегайтесь, держимся вместе."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, одну серию потяну.",
	        "Принимаю, только без суеты."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня выступление, пас.",
	        "Отложим до свободного вечера."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На съёмке, позже на связи.",
	        "Сейчас дела, потом в лобби."
	      ]
	    }
	  }
	},
	{
	  "name": "Сергей Симонов",
	  "role": "SUPPORT",
	  "base": 35,
	  "seed_elo": 750,
	  "age": 48,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Видеоблогер",
	  "occupation_label_en": "Video creator",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.55,
	    "TRAIN": 0.65,
	    "TEAM": 0.95,
	    "AIM": 0.43,
	    "DM": 0.35,
	    "REST": 1.3,
	    "OTHER": 1.25
	  },
	  "media_traits": [
	    "WARM",
	    90,
	    91,
	    46
	  ],
	  "media_goal": [
	    "Найти постоянных друзей для спокойной игры и освоить командные гранаты",
	    "Find a regular group of friends and master team utility."
	  ],
	  "legend_stats": {
	    "start": [
	      30,
	      29,
	      30,
	      31,
	      34,
	      37,
	      39,
	      42,
	      61,
	      35
	    ],
	    "caps": [
	      52,
	      50,
	      53,
	      54,
	      57,
	      62,
	      65,
	      68,
	      77,
	      59
	    ],
	    "maps": [
	      35,
	      38,
	      31,
	      30,
	      34
	    ],
	    "consistency": 45,
	    "potential": 61,
	    "style": "Спокойная поддержка и доброжелательные коллы"
	  },
	  "ru": "Игровой Дон Симон ценит дружелюбные матчи и поддерживает команду даже при плохом счёте. Предпочитает короткие сессии после записи роликов, развивает гранаты и позиционную дисциплину. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Don Simon values friendly matches and keeps communication positive under pressure. Short sessions after recording videos emphasize utility and positional discipline. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Всем добра, как настроение?",
	        "Привет, хорошей игры нам."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Ничего страшного, следующий раунд наш.",
	        "Флешку дам, выходите вместе."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "С удовольствием, зовите.",
	        "Го, сыграем по-доброму."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят роликом, завтра.",
	        "Отдохну сегодня, спасибо за приглашение."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Записываю видео, позже напишу.",
	        "Сейчас не у компьютера, вернусь."
	      ]
	    }
	  }
	},
	{
	  "name": "Николай Должанский",
	  "role": "RIFLER",
	  "base": 32,
	  "seed_elo": 650,
	  "age": 54,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и шоумен",
	  "occupation_label_en": "Musician and entertainer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.48,
	    "TRAIN": 0.44,
	    "TEAM": 0.69,
	    "AIM": 0.52,
	    "DM": 0.36,
	    "REST": 1.2,
	    "OTHER": 1.53
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    51,
	    79,
	    55
	  ],
	  "media_goal": [
	    "Выработать стабильный ритм игры и впервые выиграть три матча подряд",
	    "Develop a steady playing rhythm and win three matches in a row."
	  ],
	  "legend_stats": {
	    "start": [
	      32,
	      30,
	      33,
	      35,
	      31,
	      29,
	      30,
	      27,
	      48,
	      34
	    ],
	    "caps": [
	      54,
	      53,
	      57,
	      59,
	      54,
	      52,
	      53,
	      49,
	      70,
	      58
	    ],
	    "maps": [
	      32,
	      29,
	      28,
	      31,
	      30
	    ],
	    "consistency": 32,
	    "potential": 57,
	    "style": "Импровизация и смена темпа"
	  },
	  "ru": "Вымышленный Должанский совмещает музыкальные выступления с любительскими матчами. Любит импровизировать и менять темп, а результат зависит от точности, разменов и восстановления между сессиями. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Dolzhansky balances performances and amateur matches. Improvisation and changes of pace are his style; accuracy, trades and recovery determine results. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, какой сегодня бит у карты?",
	        "Привет, пора поймать ритм."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Поменяем темп, не повторяем один выход.",
	        "Дайте размен, я подстроюсь."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, пока есть окно.",
	        "Залетаю, если успеем до студии."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня репетиция, не успею.",
	        "Пас, нужно закончить трек."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас у микрофона, отвечу позже.",
	        "На записи, не теряйте."
	      ]
	    }
	  }
	},
	{
	  "name": "Сергей Зверев",
	  "role": "SUPPORT",
	  "base": 27,
	  "seed_elo": 450,
	  "age": 63,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стилист и исполнитель",
	  "occupation_label_en": "Stylist and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.3,
	    "TRAIN": 0.42,
	    "TEAM": 0.55,
	    "AIM": 0.31,
	    "DM": 0.23,
	    "REST": 1.45,
	    "OTHER": 1.65
	  },
	  "media_traits": [
	    "RESERVED",
	    70,
	    73,
	    42
	  ],
	  "media_goal": [
	    "Освоить базовые позиции и провести первую серию без спешки",
	    "Master basic positions and complete a first series without rushing."
	  ],
	  "legend_stats": {
	    "start": [
	      22,
	      25,
	      23,
	      24,
	      28,
	      30,
	      32,
	      34,
	      44,
	      27
	    ],
	    "caps": [
	      45,
	      48,
	      46,
	      48,
	      52,
	      55,
	      57,
	      61,
	      66,
	      50
	    ],
	    "maps": [
	      25,
	      28,
	      22,
	      23,
	      26
	    ],
	    "consistency": 39,
	    "potential": 53,
	    "style": "Аккуратная поддержка и редкие матчи"
	  },
	  "ru": "Игровой Зверев редко выходит в очередь между творческими проектами. Его приоритет — аккуратная поддержка и спокойное освоение карт; успех не зависит от известности, а тренировки конкурируют с рабочим временем. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Zverev queues infrequently between creative projects. Careful support and learning maps take priority; fame does not confer wins, and practice competes with work commitments. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что у нас за карта?",
	        "Всем привет, без лишней суеты."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Вот это раунд, теперь соберёмся.",
	        "Я помогу гранатой, только дайте тайминг."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, одну карту сыграю.",
	        "Принимаю, если недолго."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка, не получится.",
	        "Пас, оставим на другой день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На подготовке к выступлению.",
	        "Сейчас занят образом, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Николай Воронов",
	  "role": "SUPPORT",
	  "base": 30,
	  "seed_elo": 550,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант",
	  "occupation_label_en": "Musician",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.45,
	    "TRAIN": 0.79,
	    "TEAM": 0.78,
	    "AIM": 0.46,
	    "DM": 0.39,
	    "REST": 1.2,
	    "OTHER": 1.48
	  },
	  "media_traits": [
	    "CALM",
	    85,
	    65,
	    58
	  ],
	  "media_goal": [
	    "Освоить тайминги двух карт и найти стабильного напарника",
	    "Learn timings on two maps and find a reliable teammate."
	  ],
	  "legend_stats": {
	    "start": [
	      26,
	      28,
	      26,
	      29,
	      30,
	      34,
	      35,
	      40,
	      42,
	      31
	    ],
	    "caps": [
	      51,
	      54,
	      52,
	      56,
	      56,
	      63,
	      64,
	      69,
	      67,
	      58
	    ],
	    "maps": [
	      28,
	      33,
	      30,
	      26,
	      29
	    ],
	    "consistency": 42,
	    "potential": 60,
	    "style": "Ритмичные тайминги и терпеливая раскидка"
	  },
	  "ru": "Игровой Воронов переносит музыкальный ритм в тренировку таймингов и гранат. Матчи идут в свободные часы между творческой работой, а постепенное развитие зависит от терпения и командной практики. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Voronov brings musical rhythm into timing and utility practice. Matches fit between creative commitments, with progress driven by patience and team practice. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, сыграем в одном ритме?",
	        "Здорово, какую карту учим?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подождите мой тайминг на флешку.",
	        "Давайте синхронно, не по одному."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время до репетиции.",
	        "Принимаю, давай отработаем карту."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня музыка, катку перенесём.",
	        "Пас, хочу закончить упражнение."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Репетирую, потом отвечу.",
	        "Сейчас за клавишами, позже в игру."
	      ]
	    }
	  }
	},
	{
	  "name": "Кузьма Гридин",
	  "role": "RIFLER",
	  "base": 52,
	  "seed_elo": 1500,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стример",
	  "occupation_label_en": "Streamer",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.13,
	    "TRAIN": 0.96,
	    "TEAM": 0.85,
	    "AIM": 1.03,
	    "DM": 0.86,
	    "REST": 1.02,
	    "OTHER": 1.12
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    65,
	    76,
	    83
	  ],
	  "media_goal": [
	    "Преодолеть 2000 ELO без смены постоянного стака",
	    "Break 2000 ELO while keeping a consistent squad."
	  ],
	  "legend_stats": {
	    "start": [
	      54,
	      55,
	      53,
	      52,
	      57,
	      48,
	      50,
	      45,
	      57,
	      52
	    ],
	    "caps": [
	      76,
	      77,
	      76,
	      74,
	      79,
	      70,
	      73,
	      68,
	      78,
	      75
	    ],
	    "maps": [
	      56,
	      51,
	      48,
	      47,
	      50
	    ],
	    "consistency": 55,
	    "potential": 75,
	    "style": "Активный гринд и точные размены"
	  },
	  "ru": "Игровой Кузьма строит соревновательную карьеру вокруг регулярных тренировок и вечернего рейтинга. Ироничная коммуникация сочетается с серьёзным отношением к разменам, разбору ошибок и стабильности. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Kuzma builds his competitive career around regular practice and evening ranked sessions. Dry humor accompanies a serious approach to trades, reviewing mistakes and consistency. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, кто сегодня гриндит?",
	        "Здорово, карту уже выбрали?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Разменяйте меня, не стойте за стеной.",
	        "Давайте без героизма, играем по инфе."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, я размялся.",
	        "Залетаю, если стак полный."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой эфир, завтра.",
	        "Устал, не хочу сливать рейтинг."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На стриме, потом гляну инвайт.",
	        "Разбираю демку, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Сергей Бурунов",
	  "role": "RIFLER",
	  "base": 42,
	  "seed_elo": 1100,
	  "age": 49,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Актёр",
	  "occupation_label_en": "Actor",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.57,
	    "TRAIN": 0.7,
	    "TEAM": 0.94,
	    "AIM": 0.55,
	    "DM": 0.47,
	    "REST": 1.25,
	    "OTHER": 1.46
	  },
	  "media_traits": [
	    "WARM",
	    68,
	    85,
	    62
	  ],
	  "media_goal": [
	    "Собрать дружескую команду и стать надёжным вторым номером",
	    "Build a friendly squad and become its reliable second contact."
	  ],
	  "legend_stats": {
	    "start": [
	      39,
	      40,
	      40,
	      37,
	      43,
	      47,
	      46,
	      42,
	      61,
	      42
	    ],
	    "caps": [
	      62,
	      65,
	      65,
	      61,
	      67,
	      71,
	      70,
	      66,
	      79,
	      67
	    ],
	    "maps": [
	      44,
	      46,
	      40,
	      39,
	      42
	    ],
	    "consistency": 49,
	    "potential": 69,
	    "style": "Комедийная коммуникация и своевременные размены"
	  },
	  "ru": "Вымышленный Бурунов играет после съёмок и предпочитает живую командную коммуникацию. Его игровой стиль строится на разменах и адаптации, а нерегулярная занятость делает планирование тренировок важным. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Burunov plays after shoots and enjoys lively team communication. Trades and adaptation define his style, while irregular commitments make practice planning important. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здрасте, коллеги, что за сценарий?",
	        "Привет, все роли распределили?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте без дубля этого раунда.",
	        "Я за тобой, если что — разменяю."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Ладно, сыграем сцену до конца.",
	        "Го, пока окно между съёмками."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня смена, не получится.",
	        "Перенесём, надо выспаться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На площадке, отвечу потом.",
	        "Сейчас записываю реплики, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Гарик Харламов",
	  "role": "SUPPORT",
	  "base": 46,
	  "seed_elo": 1250,
	  "age": 45,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Комик и актёр",
	  "occupation_label_en": "Comedian and actor",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.68,
	    "TRAIN": 0.78,
	    "TEAM": 1.05,
	    "AIM": 0.65,
	    "DM": 0.55,
	    "REST": 1.19,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    66,
	    89,
	    69
	  ],
	  "media_goal": [
	    "Выиграть любительский турнир с постоянной пятёркой",
	    "Win an amateur tournament with a regular five-player squad."
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      45,
	      42,
	      43,
	      46,
	      49,
	      48,
	      51,
	      64,
	      44
	    ],
	    "caps": [
	      67,
	      70,
	      67,
	      68,
	      71,
	      73,
	      73,
	      77,
	      82,
	      69
	    ],
	    "maps": [
	      48,
	      46,
	      43,
	      41,
	      44
	    ],
	    "consistency": 51,
	    "potential": 72,
	    "style": "Командная импровизация и поддержка"
	  },
	  "ru": "Игровой Харламов сочетает юмор с полезной командной информацией и поддержкой выхода. Съёмки ограничивают доступность, поэтому он старается ценить короткие совместные тренировки и сыгранность. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Kharlamov combines humor with useful calls and team support. Recording commitments limit availability, so short team sessions and coordination matter. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Ну что, состав комедии готов?",
	        "Привет, давайте сегодня без трагедии."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Шутки потом, флешка сейчас.",
	        "Не повторяем номер, поменяем выход."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, только без сольного концерта.",
	        "Принимаю, зови пятого."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, не успею.",
	        "Пас, перенесём наш спектакль."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На съёмке, позже в чат.",
	        "Сейчас рабочий эфир."
	      ]
	    }
	  }
	},
	{
	  "name": "Дмитрий Нагиев",
	  "role": "IGL",
	  "base": 41,
	  "seed_elo": 1000,
	  "age": 59,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Актёр и ведущий",
	  "occupation_label_en": "Actor and presenter",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.53,
	    "TRAIN": 0.81,
	    "TEAM": 0.95,
	    "AIM": 0.46,
	    "DM": 0.35,
	    "REST": 1.28,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "RESERVED",
	    82,
	    65,
	    72
	  ],
	  "media_goal": [
	    "Организовать стабильную команду и улучшить управление экономикой",
	    "Organize a consistent squad and improve its economy management."
	  ],
	  "legend_stats": {
	    "start": [
	      34,
	      33,
	      35,
	      34,
	      39,
	      55,
	      49,
	      46,
	      60,
	      45
	    ],
	    "caps": [
	      55,
	      54,
	      57,
	      56,
	      62,
	      79,
	      73,
	      70,
	      81,
	      69
	    ],
	    "maps": [
	      42,
	      47,
	      41,
	      43,
	      39
	    ],
	    "consistency": 56,
	    "potential": 71,
	    "style": "Контроль темпа и капитанская дисциплина"
	  },
	  "ru": "Игровой Нагиев предпочитает короткие точные указания, контролирует темп и старается не тратить раунды впустую. Работа ведущего и актёра ограничивает число матчей, а лидерство требует реальной сыгранности. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Nagiev favors short precise calls, tempo control and efficient rounds. Acting and hosting limit match availability, and leadership depends on genuine team coordination. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здравствуйте, у нас есть план?",
	        "Добрый вечер, распределим роли."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Без лишних слов: закуп и размен.",
	        "Сначала информация, затем решение."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, сыграю одну серию.",
	        "Принимаю, соберите состав."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня смена, отложим.",
	        "Нет, времени на полноценную игру нет."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи передачи, позже.",
	        "Сейчас работаю, вернусь."
	      ]
	    }
	  }
	},
	{
	  "name": "Денис Кукояка",
	  "role": "RIFLER",
	  "base": 49,
	  "seed_elo": 1350,
	  "age": 40,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Блогер и музыкант",
	  "occupation_label_en": "Creator and musician",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.87,
	    "TEAM": 1.1,
	    "AIM": 0.73,
	    "DM": 0.6,
	    "REST": 1.15,
	    "OTHER": 1.44
	  },
	  "media_traits": [
	    "LOYAL",
	    79,
	    90,
	    77
	  ],
	  "media_goal": [
	    "Собрать медийную пятёрку и пройти квалификацию любительского кубка",
	    "Form a creator squad and qualify for an amateur cup."
	  ],
	  "legend_stats": {
	    "start": [
	      48,
	      47,
	      49,
	      47,
	      51,
	      48,
	      50,
	      46,
	      63,
	      47
	    ],
	    "caps": [
	      71,
	      70,
	      73,
	      70,
	      74,
	      71,
	      75,
	      70,
	      82,
	      72
	    ],
	    "maps": [
	      51,
	      48,
	      45,
	      42,
	      47
	    ],
	    "consistency": 55,
	    "potential": 73,
	    "style": "Командные размены и гибкий темп"
	  },
	  "ru": "Игровой Кукояка совмещает музыкальные проекты и съёмки с регулярными катками друзей. Развивает размены и совместные выходы, а расписание студии влияет на выбор тренировок и турниров. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Kukoyaka balances music and filming with regular matches among friends. Trades and coordinated entries are his focus, while studio commitments shape practice and tournament choices. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, собираемся после студии?",
	        "Привет, кто сегодня в стеке?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "На разменах играем, не разбегаемся.",
	        "Сначала раскидка, потом ускоряемся."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, зови ребят.",
	        "Принимаю, есть свободный вечер."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись трека, пас.",
	        "Давай после съёмок."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В студии, позже отвечу.",
	        "Сейчас коллаборация, вернусь."
	      ]
	    }
	  }
	},
	{
	  "name": "Yatoro",
	  "role": "ENTRY",
	  "base": 59,
	  "seed_elo": 2008,
	  "age": 23,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "https://cybersport.metaratings.ru/news/yatoro-podnyal-10-uroven-faceit-za-20-matchei-v-counter-strike-2-506598/",
	  "source_elo": 2008,
	  "reference_status": "PUBLIC_ELO",
	  "source_elo_date": "2025-07-31",
	  "source_faceit_handle": "hoshibatis3a",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.85,
	    "TRAIN": 0.88,
	    "TEAM": 0.64,
	    "AIM": 0.92,
	    "DM": 0.78,
	    "REST": 1.12,
	    "OTHER": 1.65
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    74,
	    55,
	    90
	  ],
	  "media_goal": [
	    "Удержать десятый уровень в перерывах между тренировками Dota",
	    "Keep level ten between Dota practice sessions"
	  ],
	  "legend_stats": {
	    "start": [
	      63,
	      66,
	      57,
	      62,
	      60,
	      65,
	      56,
	      48,
	      54,
	      67
	    ],
	    "caps": [
	      80,
	      83,
	      75,
	      81,
	      79,
	      84,
	      76,
	      69,
	      75,
	      85
	    ],
	    "maps": [
	      61,
	      54,
	      48,
	      47,
	      58
	    ],
	    "consistency": 62,
	    "potential": 80,
	    "style": "Первый контакт и клатчи"
	  },
	  "ru": "Керри, двукратный чемпион The International. В игре предпочитает самостоятельные решения в конце раунда и короткие интенсивные разминки. 2008 ELO — опубликованный результат на 31.07.2025, не текущий рейтинг. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель; исторический рейтинг указан отдельно.",
	  "en": "Two-time International champion and carry. This game version favors independent late-round decisions and short intensive warmups. The 2008 Elo seed is a published snapshot from July 31, 2025, not a current rating. Age, personality, CS skills, future career and schedule are fictional game parameters; the historical rating is separately sourced.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, есть свободное окно после прака?",
	        "Привет, одну карту успею."
	      ],
	      "en": [
	        "Hey, ready for a couple of maps?",
	        "Hi, any room for an entry?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай флеш, первый контакт возьму.",
	        "Не торопись, сыграем клатч от времени."
	      ],
	      "en": [
	        "I'll take the first duel, trade me.",
	        "Reset the round; we can still win it."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все готовы сейчас.",
	        "Залетаю, до следующего прака есть время."
	      ],
	      "en": [
	        "Sure, let's start before practice.",
	        "I'm in for a map or two."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня тренировка в Доте, пас.",
	        "Не успею серию, давай в другой день."
	      ],
	      "en": [
	        "Dota practice comes first today.",
	        "Not tonight, need a proper break."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас командный прак.",
	        "Разбираем игры, напишу позже."
	      ],
	      "en": [
	        "In a team session now.",
	        "Reviewing the last series."
	      ]
	    }
	  }
	},
	{
	  "name": "RAMZES666",
	  "role": "RIFLER",
	  "base": 63,
	  "seed_elo": 2200,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 1.03,
	    "TRAIN": 0.82,
	    "TEAM": 0.83,
	    "AIM": 0.94,
	    "DM": 0.85,
	    "REST": 1.08,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    58,
	    71,
	    87
	  ],
	  "media_goal": [
	    "Выиграть любительский CS-турнир, не забрасывая Dota",
	    "Win an amateur CS tournament without neglecting Dota"
	  ],
	  "legend_stats": {
	    "start": [
	      65,
	      62,
	      64,
	      61,
	      64,
	      68,
	      62,
	      50,
	      59,
	      63
	    ],
	    "caps": [
	      83,
	      81,
	      83,
	      80,
	      82,
	      85,
	      80,
	      71,
	      79,
	      82
	    ],
	    "maps": [
	      64,
	      59,
	      53,
	      51,
	      58
	    ],
	    "consistency": 59,
	    "potential": 82,
	    "style": "Контроль темпа и агрессивные размены"
	  },
	  "ru": "Известен выступлениями на профессиональной сцене Dota 2. Игровая версия любит инициативу и размены, но должна соблюдать рабочий график и восстанавливаться после длинных игровых дней. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Known for his professional Dota 2 career. His fictional CS counterpart favors initiative and trades while balancing work and recovery. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть стак на пару карт?",
	        "Привет, что по маппулу?"
	      ],
	      "en": [
	        "What's up, got a five-stack?",
	        "Hey, which map are we playing?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте заберём пространство и разменяемся.",
	        "Если дали инфу, можно ускориться."
	      ],
	      "en": [
	        "Let's pressure them together.",
	        "Don't give away a free opening kill."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, только без долгого ожидания.",
	        "Принимаю, разомнусь пять минут."
	      ],
	      "en": [
	        "Send the invite, I'm ready.",
	        "I'll join if we start now."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотный график, не могу.",
	        "Пас, завтра рано вставать на прак."
	      ],
	      "en": [
	        "Busy with Dota today.",
	        "I'll play another evening."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На командной тренировке.",
	        "Сейчас разбираем драфт, позже."
	      ],
	      "en": [
	        "In a scrim right now.",
	        "Finishing a team review."
	      ]
	    }
	  }
	},
	{
	  "name": "Collapse",
	  "role": "ENTRY",
	  "base": 54,
	  "seed_elo": 1750,
	  "age": 24,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.66,
	    "TRAIN": 0.79,
	    "TEAM": 0.78,
	    "AIM": 0.7,
	    "DM": 0.52,
	    "REST": 1.14,
	    "OTHER": 1.83
	  },
	  "media_traits": [
	    "CALM",
	    85,
	    61,
	    83
	  ],
	  "media_goal": [
	    "Научиться открывать раунды под синхронные гранаты",
	    "Master synchronized utility entries"
	  ],
	  "legend_stats": {
	    "start": [
	      56,
	      55,
	      54,
	      58,
	      51,
	      63,
	      61,
	      53,
	      57,
	      56
	    ],
	    "caps": [
	      75,
	      75,
	      74,
	      79,
	      72,
	      83,
	      82,
	      74,
	      78,
	      77
	    ],
	    "maps": [
	      55,
	      52,
	      48,
	      45,
	      50
	    ],
	    "consistency": 65,
	    "potential": 77,
	    "style": "Терпеливая инициация под команду"
	  },
	  "ru": "Оффлейнер, двукратный чемпион The International. В вымышленном CS-профиле специализируется на подготовленном первом контакте: ждёт поддержку, выбирает момент и помогает команде занять пространство. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Two-time International champion and offlaner. The fictional CS profile specializes in prepared first contact, timing and gaining space for teammates. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто сегодня даёт флешки?",
	        "Здорово, есть план на карту?"
	      ],
	      "en": [
	        "Hi, need someone to take space?",
	        "Hey, what is our setup?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Выйду первым, когда гранаты готовы.",
	        "Лучше подождать размен, чем отдать себя."
	      ],
	      "en": [
	        "I'll initiate; keep the trade close.",
	        "Wait for their utility before we move."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, сыграем от команды.",
	        "Принимаю, если успеем до прака."
	      ],
	      "en": [
	        "Sure, one map before practice.",
	        "I'm in, let's set up the roles."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня весь день командные дела.",
	        "Пас, отдохну после серии."
	      ],
	      "en": [
	        "Team schedule is full today.",
	        "Let's find a better time."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На разборе командных игр.",
	        "Сейчас занят тренировкой в Доте."
	      ],
	      "en": [
	        "Preparing with the team.",
	        "On Dota practice duty."
	      ]
	    }
	  }
	},
	{
	  "name": "Satanic",
	  "role": "ENTRY",
	  "base": 49,
	  "seed_elo": 1400,
	  "age": 19,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.69,
	    "TRAIN": 1.05,
	    "TEAM": 0.59,
	    "AIM": 1.09,
	    "DM": 0.77,
	    "REST": 1.1,
	    "OTHER": 1.9
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    59,
	    53,
	    95
	  ],
	  "media_goal": [
	    "Развить стабильную механику и заработать десятый уровень",
	    "Develop consistent mechanics and earn level ten"
	  ],
	  "legend_stats": {
	    "start": [
	      56,
	      61,
	      48,
	      55,
	      52,
	      50,
	      46,
	      40,
	      44,
	      55
	    ],
	    "caps": [
	      82,
	      86,
	      74,
	      82,
	      78,
	      76,
	      74,
	      68,
	      73,
	      82
	    ],
	    "maps": [
	      49,
	      45,
	      40,
	      39,
	      47
	    ],
	    "consistency": 44,
	    "potential": 80,
	    "style": "Механический рост и быстрые пики"
	  },
	  "ru": "Молодой керри профессиональной сцены. Игровой образ — перспективный любитель CS, который быстро учится механике, но ещё осваивает позиционную дисциплину и распределение времени между дисциплинами. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Young professional carry. This fictional CS counterpart learns mechanics quickly but is still developing positional discipline and balancing two games. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть время на одну?",
	        "Йо, я после разминки."
	      ],
	      "en": [
	        "Hey, anyone grinding today?",
	        "Hi, can we warm up first?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Попробую открыть угол, разменяйте.",
	        "Давайте ещё раз отработаем этот выход."
	      ],
	      "en": [
	        "Flash me in, I'll take contact.",
	        "Let's fix the timing, not just rush."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если быстро соберёмся.",
	        "Залетаю, хочу потренировать пики."
	      ],
	      "en": [
	        "I'm in if we start soon.",
	        "Sure, after my warm-up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня праки, не успею.",
	        "Пас, надо восстановиться."
	      ],
	      "en": [
	        "Need to finish main practice first.",
	        "Taking a break today."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас играю тренировочную серию в Доте.",
	        "Разбираю ошибку, потом отвечу."
	      ],
	      "en": [
	        "In a Dota session.",
	        "Working on my mechanics."
	      ]
	    }
	  }
	},
	{
	  "name": "Dendi",
	  "role": "RIFLER",
	  "base": 46,
	  "seed_elo": 1350,
	  "age": 36,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.76,
	    "TRAIN": 0.66,
	    "TEAM": 0.89,
	    "AIM": 0.53,
	    "DM": 0.42,
	    "REST": 1.18,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "WARM",
	    91,
	    91,
	    70
	  ],
	  "media_goal": [
	    "Собрать стак друзей и выиграть честный любительский кубок",
	    "Build a friendly stack and win an amateur cup"
	  ],
	  "legend_stats": {
	    "start": [
	      44,
	      42,
	      45,
	      43,
	      47,
	      59,
	      55,
	      54,
	      68,
	      49
	    ],
	    "caps": [
	      64,
	      63,
	      65,
	      63,
	      67,
	      79,
	      75,
	      76,
	      85,
	      70
	    ],
	    "maps": [
	      48,
	      50,
	      43,
	      41,
	      46
	    ],
	    "consistency": 60,
	    "potential": 72,
	    "style": "Дружелюбные размены и импровизация"
	  },
	  "ru": "Чемпион первого The International и легенда Dota. В игровой версии совмещает публичную деятельность с дружескими матчами CS и предпочитает командный комфорт погоне за рейтингом. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Winner of the first International and a Dota legend. His fictional profile balances public commitments with friendly CS matches and values teamwork over rating alone. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Давайте хорошую игру сыграем.",
	        "Здорово, кто с нами сегодня?"
	      ],
	      "en": [
	        "Hey friends, got room for one?",
	        "Hi, what map sounds fun?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте не расстраиваться, ещё много раундов.",
	        "Я подстрахую, выходите вместе."
	      ],
	      "en": [
	        "Let's play together and keep it simple.",
	        "Nice try, we'll adjust next round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Конечно, зови друзей.",
	        "Го, будет интересно."
	      ],
	      "en": [
	        "Sure, happy to join.",
	        "Invite me for a relaxed stack."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят, но спасибо за инвайт.",
	        "Давай в другой день, без спешки."
	      ],
	      "en": [
	        "Other plans today, next time.",
	        "I'm taking the evening off."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят проектом по Доте.",
	        "Вернусь после эфира."
	      ],
	      "en": [
	        "Recording something now.",
	        "Busy with Dota content."
	      ]
	    }
	  }
	},
	{
	  "name": "Miposhka",
	  "role": "IGL",
	  "base": 49,
	  "seed_elo": 1450,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.53,
	    "TRAIN": 0.81,
	    "TEAM": 0.97,
	    "AIM": 0.45,
	    "DM": 0.36,
	    "REST": 1.2,
	    "OTHER": 1.68
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    94,
	    72,
	    76
	  ],
	  "media_goal": [
	    "Выстроить систему коллов и выиграть матч за счёт экономики",
	    "Build a calling system and win through economy"
	  ],
	  "legend_stats": {
	    "start": [
	      42,
	      40,
	      43,
	      43,
	      45,
	      66,
	      62,
	      63,
	      72,
	      52
	    ],
	    "caps": [
	      62,
	      60,
	      63,
	      63,
	      65,
	      86,
	      82,
	      84,
	      89,
	      73
	    ],
	    "maps": [
	      51,
	      55,
	      50,
	      49,
	      47
	    ],
	    "consistency": 68,
	    "potential": 75,
	    "style": "Командная экономика и поздние решения"
	  },
	  "ru": "Двукратный чемпион The International, известный опытом капитана. В вымышленной версии CS переносит внимание к коммуникации, ресурсам и подготовке в роль IGL; механические навыки развиваются отдельно. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Two-time International champion known for captaincy. His fictional CS IGL profile emphasizes communication, resources and preparation; mechanical skills develop independently. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто у нас отвечает за коллы?",
	        "Здорово, давай согласуем роли."
	      ],
	      "en": [
	        "Hi, who's making the calls?",
	        "Hey, let's agree on the roles."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала экономика, потом решение.",
	        "Не пикаем по одному, дождёмся информации."
	      ],
	      "en": [
	        "Save utility for the retake.",
	        "Give short info and we'll adapt."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все согласны с планом.",
	        "Принимаю, есть время на одну серию."
	      ],
	      "en": [
	        "Sure, let's play with a clear plan.",
	        "I'm in for a coordinated game."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня разбор командных игр, пас.",
	        "Давай перенесём, сейчас нет окна."
	      ],
	      "en": [
	        "Dota team commitments today.",
	        "Let's play when we're all free."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На стратегическом разборе.",
	        "Сейчас занят подготовкой команды."
	      ],
	      "en": [
	        "Reviewing team strategy.",
	        "Busy with the next session."
	      ]
	    }
	  }
	},
	{
	  "name": "Mira",
	  "role": "SUPPORT",
	  "base": 50,
	  "seed_elo": 1500,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.59,
	    "TRAIN": 0.78,
	    "TEAM": 1.01,
	    "AIM": 0.57,
	    "DM": 0.45,
	    "REST": 1.16,
	    "OTHER": 1.78
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    58,
	    78
	  ],
	  "media_goal": [
	    "Освоить раскидки на пяти картах и стать надёжным саппортом",
	    "Master utility on five maps and become a dependable support"
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      49,
	      46,
	      49,
	      47,
	      60,
	      63,
	      68,
	      57,
	      51
	    ],
	    "caps": [
	      67,
	      70,
	      67,
	      71,
	      68,
	      80,
	      83,
	      86,
	      78,
	      74
	    ],
	    "maps": [
	      50,
	      53,
	      48,
	      45,
	      52
	    ],
	    "consistency": 64,
	    "potential": 76,
	    "style": "Утилити и своевременная подстраховка"
	  },
	  "ru": "Двукратный чемпион The International, известный игрой на позиции поддержки. В CS его вымышленная версия любит своевременные гранаты, перекрытие углов и размены, а не погоню за личной статистикой. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Two-time International champion known for support play. The fictional CS profile prioritizes timely utility, covering angles and trades over individual stats. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, я на саппорте.",
	        "Здорово, какие гранаты нужны?"
	      ],
	      "en": [
	        "Hey, need a support player?",
	        "Hi, what map are you queuing?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Скажи тайминг, дам флеш.",
	        "Я закрою угол, не спешите."
	      ],
	      "en": [
	        "I'll flash for your contact.",
	        "Hold the crossfire; don't overextend."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, могу сыграть одну.",
	        "Принимаю, если есть готовый стак."
	      ],
	      "en": [
	        "Sure, send the invite.",
	        "I have time before the team session."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня в Доте плотный день.",
	        "Пас, уже договорился о тренировке."
	      ],
	      "en": [
	        "Not free today, got practice.",
	        "Let's move it to tomorrow."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На праке, позже на связи.",
	        "Сейчас разбираю карту с командой."
	      ],
	      "en": [
	        "In a team practice block.",
	        "Reviewing utility setups."
	      ]
	    }
	  }
	},
	{
	  "name": "Larl",
	  "role": "RIFLER",
	  "base": 52,
	  "seed_elo": 1550,
	  "age": 24,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.66,
	    "TRAIN": 0.89,
	    "TEAM": 0.72,
	    "AIM": 0.83,
	    "DM": 0.65,
	    "REST": 1.13,
	    "OTHER": 1.7
	  },
	  "media_traits": [
	    "CALM",
	    78,
	    70,
	    85
	  ],
	  "media_goal": [
	    "Освоить разные роли и закрепиться в стабильном стаке",
	    "Learn multiple roles and settle into a reliable stack"
	  ],
	  "legend_stats": {
	    "start": [
	      53,
	      57,
	      51,
	      55,
	      55,
	      60,
	      55,
	      48,
	      55,
	      59
	    ],
	    "caps": [
	      76,
	      80,
	      74,
	      79,
	      79,
	      82,
	      78,
	      71,
	      79,
	      81
	    ],
	    "maps": [
	      55,
	      50,
	      46,
	      44,
	      52
	    ],
	    "consistency": 58,
	    "potential": 79,
	    "style": "Универсальная адаптация и тайминги"
	  },
	  "ru": "Победитель The International 2023 на позиции мидера. Игровая версия CS развивается как универсальный рифлер, который меняет темп и учится читать привычки противников, сохраняя приоритет Dota. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Winner of The International 2023 as a midlaner. His fictional CS counterpart develops as a flexible rifler, varying tempo and learning opponent habits while prioritizing Dota. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, какую карту играем?",
	        "Йо, есть место под рифлера?"
	      ],
	      "en": [
	        "Hi, want to try a different map?",
	        "Hey, who's covering mid?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Можно поменять темп в следующем раунде.",
	        "Я подстроюсь под вашу позицию."
	      ],
	      "en": [
	        "We can switch sides and adapt.",
	        "Trade first, then take the space."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть окно между играми.",
	        "Залетаю, сначала разогреюсь."
	      ],
	      "en": [
	        "Sure, let's queue a map.",
	        "I'm in if the stack is ready."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня праки до вечера.",
	        "Пас, потом попробуем."
	      ],
	      "en": [
	        "Main practice today, sorry.",
	        "I'll be free another day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас тренируюсь в Доте.",
	        "На разборе, вернусь позже."
	      ],
	      "en": [
	        "Studying the match.",
	        "Playing a Dota scrim."
	      ]
	    }
	  }
	},
	{
	  "name": "TORONTOTOKYO",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1800,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.8,
	    "TRAIN": 0.87,
	    "TEAM": 0.78,
	    "AIM": 0.91,
	    "DM": 0.72,
	    "REST": 1.05,
	    "OTHER": 1.66
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    64,
	    65,
	    91
	  ],
	  "media_goal": [
	    "Выработать стабильные решения под давлением и выиграть кубок",
	    "Develop reliable decisions under pressure and win a cup"
	  ],
	  "legend_stats": {
	    "start": [
	      60,
	      59,
	      58,
	      56,
	      59,
	      66,
	      61,
	      53,
	      60,
	      64
	    ],
	    "caps": [
	      80,
	      80,
	      79,
	      77,
	      80,
	      86,
	      82,
	      75,
	      82,
	      84
	    ],
	    "maps": [
	      58,
	      54,
	      50,
	      48,
	      57
	    ],
	    "consistency": 60,
	    "potential": 81,
	    "style": "Инициатива и гибкое чтение раунда"
	  },
	  "ru": "Чемпион The International 2021 с опытом разных ролей в Dota. Его вымышленный CS-профиль строится на инициативе, перестройке тактики и самостоятельной оценке риска. Одноимённый FACEIT-аккаунт не считается подтверждённым. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "International 2021 champion with experience across Dota roles. His fictional CS profile emphasizes initiative, tactical adaptation and independent risk assessment. A same-name FACEIT account is not treated as verified. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что по плану на карту?",
	        "Йо, готов проверить новый выход?"
	      ],
	      "en": [
	        "Hey, what's the plan for this map?",
	        "Ready to try a new execute?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Если они повторяют раунд, меняем темп.",
	        "Я займу пространство, держите размен."
	      ],
	      "en": [
	        "If they repeat the setup, change tempo.",
	        "I'll take space; cover the trade."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время до тренировки.",
	        "Принимаю, сыграем с нормальной инфой."
	      ],
	      "en": [
	        "Sure, time before practice.",
	        "I'm in if we share useful info."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотный график в Доте.",
	        "Пас, перенесём на свободный день."
	      ],
	      "en": [
	        "Dota schedule is packed today.",
	        "Pass, let's find a free day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на командной тренировке.",
	        "Разбираю драфт, отвечу позже."
	      ],
	      "en": [
	        "In team practice now.",
	        "Reviewing a draft."
	      ]
	    }
	  }
	},
	{
	  "name": "gpk",
	  "role": "ENTRY",
	  "base": 54,
	  "seed_elo": 1650,
	  "age": 25,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.92,
	    "TEAM": 0.68,
	    "AIM": 1,
	    "DM": 0.84,
	    "REST": 1.07,
	    "OTHER": 1.75
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    67,
	    56,
	    88
	  ],
	  "media_goal": [
	    "Сделать первый контакт стабильным на сильных картах",
	    "Make opening duels consistent on strongest maps"
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      60,
	      51,
	      56,
	      57,
	      59,
	      53,
	      46,
	      50,
	      60
	    ],
	    "caps": [
	      80,
	      82,
	      74,
	      79,
	      80,
	      81,
	      76,
	      69,
	      74,
	      82
	    ],
	    "maps": [
	      55,
	      52,
	      45,
	      43,
	      50
	    ],
	    "consistency": 54,
	    "potential": 79,
	    "style": "Точные дуэли и быстрые перестроения"
	  },
	  "ru": "Известен профессиональной карьерой мидера Dota. В игровой интерпретации ориентирован на индивидуальные дуэли, контроль реакции и повторяемые упражнения; доступность для CS зависит от командного графика. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Known for his professional Dota midlane career. His fictional CS version focuses on duels, reaction and repeatable drills; availability depends on team commitments. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть катка после прака?",
	        "Йо, что по серверу?"
	      ],
	      "en": [
	        "Hey, got time after scrims?",
	        "Hi, which server?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай инфу, попробую забрать первый контакт.",
	        "Не будем повторять один и тот же пик."
	      ],
	      "en": [
	        "Give me info, I'll take the first duel.",
	        "Let's not repeat the same peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, быстро соберёмся.",
	        "Залетаю, пока есть окно."
	      ],
	      "en": [
	        "Sure, assemble the stack quickly.",
	        "I'm in while I've got a gap."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят командой.",
	        "Пас, надо закончить тренировку."
	      ],
	      "en": [
	        "Team duties today.",
	        "Pass, need to finish practice."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас играю прак.",
	        "На разборе ошибок, позже."
	      ],
	      "en": [
	        "In a scrim now.",
	        "Reviewing mistakes, later."
	      ]
	    }
	  }
	},
	{
	  "name": "Save-",
	  "role": "SUPPORT",
	  "base": 50,
	  "seed_elo": 1500,
	  "age": 24,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.64,
	    "TRAIN": 0.83,
	    "TEAM": 0.88,
	    "AIM": 0.55,
	    "DM": 0.42,
	    "REST": 1.1,
	    "OTHER": 1.8
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    84,
	    69,
	    82
	  ],
	  "media_goal": [
	    "Выстроить надёжную систему поддержки на трёх картах",
	    "Build reliable support play on three maps"
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      47,
	      45,
	      46,
	      49,
	      60,
	      58,
	      65,
	      66,
	      50
	    ],
	    "caps": [
	      67,
	      71,
	      69,
	      70,
	      73,
	      81,
	      80,
	      85,
	      86,
	      74
	    ],
	    "maps": [
	      50,
	      55,
	      47,
	      54,
	      49
	    ],
	    "consistency": 62,
	    "potential": 78,
	    "style": "Точные флешки и страховка разменов"
	  },
	  "ru": "Профессиональный саппорт Dota 2. В игровой версии ценит тайминг помощи и синхронные размены, не гонится за фрагами. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 support specialist. His fictional CS profile favors coordinated utility, trades and enabling teammates over personal frags. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть окно между праками?",
	        "Здорово, кто будет первым выходить?"
	      ],
	      "en": [
	        "Hey, need a utility player?",
	        "Hi, who's taking the first contact?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай тайминг флешки, подстроюсь.",
	        "Не жми без инфы, я прикрою отход."
	      ],
	      "en": [
	        "I'll set up the flash and follow you.",
	        "Save a smoke for the late round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, только распределим гранаты.",
	        "Залетаю на одну карту до прака."
	      ],
	      "en": [
	        "Sure, I'll fill support.",
	        "Invite me if we can start before practice."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня разбор драфтов, не успею.",
	        "Пас, команде нужен полный день."
	      ],
	      "en": [
	        "Team work today, can't join.",
	        "Let's play when the schedule opens."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас командный сбор.",
	        "На разборе реплеев, позже."
	      ],
	      "en": [
	        "Reviewing support timings.",
	        "In Dota scrims now."
	      ]
	    }
	  }
	},
	{
	  "name": "Pure",
	  "role": "ENTRY",
	  "base": 53,
	  "seed_elo": 1600,
	  "age": 22,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.92,
	    "TEAM": 0.66,
	    "AIM": 0.97,
	    "DM": 0.78,
	    "REST": 1.04,
	    "OTHER": 1.82
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    60,
	    58,
	    92
	  ],
	  "media_goal": [
	    "Научиться открывать раунды без лишних смертей",
	    "Open rounds without unnecessary deaths"
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      61,
	      51,
	      55,
	      55,
	      56,
	      52,
	      43,
	      48,
	      59
	    ],
	    "caps": [
	      82,
	      86,
	      76,
	      80,
	      81,
	      82,
	      77,
	      69,
	      74,
	      85
	    ],
	    "maps": [
	      57,
	      49,
	      52,
	      44,
	      55
	    ],
	    "consistency": 52,
	    "potential": 81,
	    "style": "Резкий первый контакт с расчётом риска"
	  },
	  "ru": "Профессиональный игрок Dota 2 с опытом на кор-позициях. В игровой модели ищет первый контакт, но должен научиться ограничивать риск. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 core player. His fictional CS version seeks opening duels and must learn to manage risk. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть время на одну?",
	        "Привет, какой сервер?"
	      ],
	      "en": [
	        "Yo, room for an entry?",
	        "Hi, are we grinding ranked?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Выхожу первым под флеш, трейд рядом.",
	        "Если не пошло, меняем выход, не повторяем."
	      ],
	      "en": [
	        "Give me a flash and follow the trade.",
	        "Let's take space instead of waiting."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, разминку уже сделал.",
	        "Залетаю, если сразу стартуем."
	      ],
	      "en": [
	        "I'm in, let's start fast.",
	        "Sure, after my aim warm-up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотные праки, пас.",
	        "Надо отдохнуть перед серией."
	      ],
	      "en": [
	        "Main practice first today.",
	        "Not free for a whole map."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Играю скрим по Доте.",
	        "Разбираю линию, отвечу позже."
	      ],
	      "en": [
	        "In team practice.",
	        "Preparing for the next series."
	      ]
	    }
	  }
	},
	{
	  "name": "Nightfall",
	  "role": "AWP",
	  "base": 52,
	  "seed_elo": 1550,
	  "age": 24,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.58,
	    "TRAIN": 0.91,
	    "TEAM": 0.65,
	    "AIM": 0.87,
	    "DM": 0.61,
	    "REST": 1.15,
	    "OTHER": 1.83
	  },
	  "media_traits": [
	    "RESERVED",
	    83,
	    47,
	    84
	  ],
	  "media_goal": [
	    "Стабильно удерживать ключевые линии с AWP",
	    "Hold key angles consistently with the AWP"
	  ],
	  "legend_stats": {
	    "start": [
	      57,
	      62,
	      43,
	      49,
	      57,
	      59,
	      61,
	      47,
	      44,
	      58
	    ],
	    "caps": [
	      80,
	      85,
	      66,
	      74,
	      82,
	      83,
	      85,
	      71,
	      68,
	      82
	    ],
	    "maps": [
	      53,
	      48,
	      47,
	      58,
	      49
	    ],
	    "consistency": 65,
	    "potential": 79,
	    "style": "Контроль углов и экономия ресурсов"
	  },
	  "ru": "Профессиональный кор-игрок Dota 2. В вымышленном CS предпочитает дисциплинированные позиции и сохранение дорогого оружия. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 core player. His fictional CS profile favors disciplined angles and preserving expensive equipment. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Карта какая?",
	        "Здорово, есть место под авика?"
	      ],
	      "en": [
	        "Hi, do you have an AWP slot?",
	        "Hey, what's the map pool?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Угол держу, не мешайте перекрёстке.",
	        "Сохраняем авик, если раунд уже не вытянуть."
	      ],
	      "en": [
	        "I'll hold the angle; don't expose it.",
	        "Wait for information before the repeek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, одна карта до тренировки.",
	        "Залетаю, если роли распределены."
	      ],
	      "en": [
	        "Sure, time for one map.",
	        "I'm in if we can warm up first."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Пас, сегодня длинный командный день.",
	        "Не буду играть без разминки, завтра."
	      ],
	      "en": [
	        "Busy with team practice today.",
	        "I'll skip and recover."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На праке, позже.",
	        "Сейчас разбираем экономику в Доте."
	      ],
	      "en": [
	        "Reviewing my positioning.",
	        "In a Dota practice session."
	      ]
	    }
	  }
	},
	{
	  "name": "No[o]ne",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1800,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.69,
	    "TRAIN": 0.95,
	    "TEAM": 0.73,
	    "AIM": 0.96,
	    "DM": 0.68,
	    "REST": 1.11,
	    "OTHER": 1.8
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    76,
	    60,
	    90
	  ],
	  "media_goal": [
	    "Достичь уровня десять за счёт стабильной игры на миде карт",
	    "Reach level ten through consistent mid-map control"
	  ],
	  "legend_stats": {
	    "start": [
	      60,
	      60,
	      57,
	      55,
	      58,
	      65,
	      60,
	      52,
	      55,
	      63
	    ],
	    "caps": [
	      84,
	      83,
	      81,
	      79,
	      82,
	      88,
	      84,
	      76,
	      79,
	      86
	    ],
	    "maps": [
	      61,
	      54,
	      53,
	      49,
	      56
	    ],
	    "consistency": 65,
	    "potential": 83,
	    "style": "Контроль пространства и чтение соперника"
	  },
	  "ru": "Известный мидер Dota 2, участвовал в Dota-квалификациях на FACEIT. Это не подтверждает CS2 ELO. В игровой версии контролирует центральные позиции и адаптирует план по ходу матча. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Established Dota 2 midlaner who has participated in Dota qualifiers on FACEIT; that does not verify CS2 Elo. His fictional CS profile emphasizes mid control and adaptation. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто коллит сегодня?",
	        "Йо, что по маппулу?"
	      ],
	      "en": [
	        "Hey, got a serious stack?",
	        "Hi, let's check the veto."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Заберу мид, дайте короткую инфу.",
	        "Считайте их ротацию, не спешите на плент."
	      ],
	      "en": [
	        "They're rotating early; use the gap.",
	        "Keep the economy together and adapt."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, окно до следующего прака.",
	        "Принимаю, если играем собранно."
	      ],
	      "en": [
	        "Sure, let's play a focused series.",
	        "Invite me if the team is ready."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня по Доте квалификация, не могу.",
	        "Пас, перенесём на свободный день."
	      ],
	      "en": [
	        "Dota schedule today, sorry.",
	        "Not enough time for a full game."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Командный разбор, потом отвечу.",
	        "Сейчас занят драфтом."
	      ],
	      "en": [
	        "In a team session.",
	        "Reviewing the last match."
	      ]
	    }
	  }
	},
	{
	  "name": "Resolut1on",
	  "role": "RIFLER",
	  "base": 51,
	  "seed_elo": 1500,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.86,
	    "TEAM": 0.98,
	    "AIM": 0.69,
	    "DM": 0.52,
	    "REST": 1.14,
	    "OTHER": 1.38
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    85,
	    72,
	    78
	  ],
	  "media_goal": [
	    "Собрать универсальный стак с заменяемыми ролями",
	    "Build a versatile stack with flexible roles"
	  ],
	  "legend_stats": {
	    "start": [
	      50,
	      51,
	      52,
	      49,
	      50,
	      62,
	      58,
	      55,
	      61,
	      55
	    ],
	    "caps": [
	      72,
	      74,
	      76,
	      73,
	      74,
	      84,
	      81,
	      79,
	      85,
	      80
	    ],
	    "maps": [
	      51,
	      53,
	      50,
	      47,
	      54
	    ],
	    "consistency": 62,
	    "potential": 77,
	    "style": "Гибкость ролей и адаптация состава"
	  },
	  "ru": "Участник крупных турниров Dota 2 с опытом разных кор-ролей. Игровая версия переносит гибкость в CS и учится играть с разными составами. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 tournament veteran with experience in multiple core roles. His fictional CS version brings that flexibility to changing lineups. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кого не хватает в составе?",
	        "Здорово, могу подстроиться под роль."
	      ],
	      "en": [
	        "Hey, what role do you need?",
	        "Hi, room for a flexible rifle?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Если надо, сменю позицию на второй половине.",
	        "Сначала найдём рабочую связку, потом ускоримся."
	      ],
	      "en": [
	        "I'll fill the gap on this side.",
	        "Switch positions if the setup fails."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, готов закрыть свободную роль.",
	        "Принимаю, если состав уже собран."
	      ],
	      "en": [
	        "Sure, I'll adapt to the stack.",
	        "I'm in for a couple of maps."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня дела по Доте, перенесём.",
	        "Пас, лучше сыграть полноценную серию позже."
	      ],
	      "en": [
	        "Other commitments today.",
	        "Let's play on a free evening."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На обсуждении формата лиги.",
	        "Разбираю командные моменты, позже."
	      ],
	      "en": [
	        "Working on another session.",
	        "Busy reviewing a game."
	      ]
	    }
	  }
	},
	{
	  "name": "RodjER",
	  "role": "SUPPORT",
	  "base": 49,
	  "seed_elo": 1400,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.7,
	    "TRAIN": 0.79,
	    "TEAM": 1.04,
	    "AIM": 0.49,
	    "DM": 0.43,
	    "REST": 1.19,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "LOYAL",
	    87,
	    77,
	    73
	  ],
	  "media_goal": [
	    "Вырастить сыгранность постоянной пары",
	    "Develop reliable synergy with a regular partner"
	  ],
	  "legend_stats": {
	    "start": [
	      41,
	      45,
	      46,
	      47,
	      48,
	      58,
	      57,
	      64,
	      68,
	      49
	    ],
	    "caps": [
	      65,
	      69,
	      71,
	      72,
	      73,
	      81,
	      82,
	      86,
	      88,
	      75
	    ],
	    "maps": [
	      48,
	      52,
	      47,
	      50,
	      46
	    ],
	    "consistency": 60,
	    "potential": 76,
	    "style": "Поддержка инициативы и своевременные размены"
	  },
	  "ru": "Известен карьерой саппорта Dota 2. Игровой персонаж создаёт пространство гранатами и ценит надёжных напарников. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 support veteran. His fictional CS character creates space with utility and values dependable partners. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, кто на первом контакте?",
	        "Привет, есть место в паре?"
	      ],
	      "en": [
	        "Hi, need flashes and trades?",
	        "Hey, can I play support?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подкину флеш, сразу выходи.",
	        "Не отрывайся далеко, разменяем друг друга."
	      ],
	      "en": [
	        "I'll set up the entry and cover the retreat.",
	        "Don't split the team without information."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, прикрою на твоей позиции.",
	        "Залетаю, если играем вместе."
	      ],
	      "en": [
	        "Sure, let's play together.",
	        "I'm in if we agree on the setup."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня стрим по Доте, не успею.",
	        "Пас, нужен отдых после сессии."
	      ],
	      "en": [
	        "Busy today, let's reschedule.",
	        "Need some rest first."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На разборе саппортов.",
	        "Сейчас в эфире, позже."
	      ],
	      "en": [
	        "Preparing a stream.",
	        "Reviewing a team session."
	      ]
	    }
	  }
	},
	{
	  "name": "9pasha",
	  "role": "IGL",
	  "base": 48,
	  "seed_elo": 1350,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.69,
	    "TRAIN": 0.68,
	    "TEAM": 0.94,
	    "AIM": 0.46,
	    "DM": 0.39,
	    "REST": 1.28,
	    "OTHER": 1.29
	  },
	  "media_traits": [
	    "CALM",
	    89,
	    83,
	    70
	  ],
	  "media_goal": [
	    "Выиграть любительский кубок стабильным составом",
	    "Win an amateur cup with a stable lineup"
	  ],
	  "legend_stats": {
	    "start": [
	      40,
	      43,
	      43,
	      45,
	      46,
	      61,
	      59,
	      54,
	      71,
	      51
	    ],
	    "caps": [
	      62,
	      66,
	      67,
	      68,
	      70,
	      83,
	      82,
	      78,
	      89,
	      75
	    ],
	    "maps": [
	      47,
	      50,
	      48,
	      51,
	      45
	    ],
	    "consistency": 64,
	    "potential": 75,
	    "style": "Спокойное руководство и стабилизация команды"
	  },
	  "ru": "Ветеран профессиональной Dota 2, известный опытом офлейна. В игровой версии спокойно руководит стаком и старается сохранять командный темп. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 offlane veteran. His fictional CS character leads a stack calmly and maintains a sustainable team pace. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, мужики, что по катке?",
	        "Здорово, без суеты соберёмся."
	      ],
	      "en": [
	        "Hey, let's put together a proper stack.",
	        "Hi, who's calling tonight?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте простой раунд с понятным планом.",
	        "Не разваливаемся после одного проигрыша."
	      ],
	      "en": [
	        "Keep the buy coordinated, no solo pushes.",
	        "We can win this by playing the map."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, сыграем в удовольствие и по делу.",
	        "Принимаю, если не до утра."
	      ],
	      "en": [
	        "Sure, let's play a calm series.",
	        "Invite me when everyone's ready."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня выходной от рейтинга.",
	        "Пас, сначала закончу эфир."
	      ],
	      "en": [
	        "Not tonight, other plans.",
	        "Let's find time on the weekend."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят Дотой.",
	        "Отвечу после стрима."
	      ],
	      "en": [
	        "Busy with Dota content.",
	        "Reviewing a match."
	      ]
	    }
	  }
	},
	{
	  "name": "Afoninje",
	  "role": "RIFLER",
	  "base": 52,
	  "seed_elo": 1550,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.91,
	    "TRAIN": 0.84,
	    "TEAM": 0.83,
	    "AIM": 0.87,
	    "DM": 0.74,
	    "REST": 1.04,
	    "OTHER": 1.3
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    67,
	    76,
	    81
	  ],
	  "media_goal": [
	    "Выработать стабильный рифл на разных картах",
	    "Develop consistent rifle play across different maps"
	  ],
	  "legend_stats": {
	    "start": [
	      55,
	      56,
	      52,
	      54,
	      54,
	      59,
	      55,
	      48,
	      59,
	      57
	    ],
	    "caps": [
	      78,
	      80,
	      76,
	      79,
	      78,
	      83,
	      79,
	      72,
	      83,
	      82
	    ],
	    "maps": [
	      55,
	      52,
	      49,
	      46,
	      53
	    ],
	    "consistency": 56,
	    "potential": 79,
	    "style": "Активные дуэли и смена темпа"
	  },
	  "ru": "Известный русскоязычный мидер Dota 2. В игровой версии сочетает соревновательный азарт с медийными сессиями. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Russian-speaking Dota 2 midlane veteran. His fictional CS version mixes competitive duels with creator sessions. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, собирается стак?",
	        "Привет, сколько времени есть?"
	      ],
	      "en": [
	        "Hey, any quick ranked games?",
	        "Hi, need a rifler?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Возьму ранний контроль, потом перестроимся.",
	        "Не зацикливаемся на одной точке."
	      ],
	      "en": [
	        "I'll take the duel if you can trade.",
	        "Let's change the timing on the next round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, можно серию, если не занят эфир.",
	        "Залетаю, разогреюсь в лобби."
	      ],
	      "en": [
	        "Sure, send the invite.",
	        "I'm in for a competitive map."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня Дота, давай после.",
	        "Пас, не хочу играть на усталости."
	      ],
	      "en": [
	        "Streaming another game today.",
	        "Pass, need to finish this session."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На стриме, напишу потом.",
	        "Закончу катку в Доте и отвечу."
	      ],
	      "en": [
	        "Live on another game.",
	        "Working on content now."
	      ]
	    }
	  }
	},
	{
	  "name": "ALOHADANCE",
	  "role": "ENTRY",
	  "base": 58,
	  "seed_elo": 1900,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 1.01,
	    "TRAIN": 0.92,
	    "TEAM": 0.72,
	    "AIM": 1.08,
	    "DM": 0.88,
	    "REST": 1,
	    "OTHER": 1.27
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    65,
	    82,
	    88
	  ],
	  "media_goal": [
	    "Закрепиться на десятом уровне через контролируемую агрессию",
	    "Establish level ten through controlled aggression"
	  ],
	  "legend_stats": {
	    "start": [
	      63,
	      64,
	      58,
	      61,
	      61,
	      57,
	      56,
	      47,
	      59,
	      63
	    ],
	    "caps": [
	      86,
	      88,
	      81,
	      85,
	      84,
	      81,
	      80,
	      72,
	      83,
	      87
	    ],
	    "maps": [
	      61,
	      57,
	      53,
	      48,
	      59
	    ],
	    "consistency": 58,
	    "potential": 82,
	    "style": "Быстрые пики и неожиданные смены направления"
	  },
	  "ru": "Профессиональный игрок и стример Dota 2. Одноимённый CS2 FACEIT-профиль ALOHADANCE-- связан с другим киберспортсменом; рейтинг здесь вымышленный. Игровая версия любит быстрые размены и нестандартный темп. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 player and streamer. The similarly named CS2 FACEIT profile ALOHADANCE-- is associated with another esports player; this seed is fictional. His CS version favors fast trades and tempo changes. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, что по движу?",
	        "Привет, катка быстрая есть?"
	      ],
	      "en": [
	        "Yo, anything going on?",
	        "Hey, got a quick game?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай флеш, попробую быстрый контакт.",
	        "Поменяем темп, они уже читают выход."
	      ],
	      "en": [
	        "Flash me in for fast contact.",
	        "Change tempo; they've read our execute."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, залетаю на рейтинг.",
	        "Принимаю, если стартуем сейчас."
	      ],
	      "en": [
	        "Sure, I'm in for ranked.",
	        "Invite me if we're starting now."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой формат стрима.",
	        "Пас, до следующего эфира."
	      ],
	      "en": [
	        "Different stream format today.",
	        "Pass until the next stream."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В эфире, потом личку посмотрю.",
	        "Сейчас на Дота-сессии."
	      ],
	      "en": [
	        "Live now, messages later.",
	        "In a Dota session."
	      ]
	    }
	  }
	},
	{
	  "name": "Daxak",
	  "role": "IGL",
	  "base": 54,
	  "seed_elo": 1600,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.67,
	    "TRAIN": 1,
	    "TEAM": 0.89,
	    "AIM": 0.6,
	    "DM": 0.48,
	    "REST": 1.1,
	    "OTHER": 1.78
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    82,
	    56,
	    88
	  ],
	  "media_goal": [
	    "Собрать собственную книгу тактик и проверить её в турнире",
	    "Build a tactical playbook and validate it in a tournament"
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      49,
	      48,
	      48,
	      51,
	      67,
	      65,
	      62,
	      63,
	      53
	    ],
	    "caps": [
	      70,
	      73,
	      72,
	      73,
	      76,
	      89,
	      87,
	      85,
	      85,
	      78
	    ],
	    "maps": [
	      51,
	      55,
	      54,
	      57,
	      49
	    ],
	    "consistency": 64,
	    "potential": 81,
	    "style": "Нестандартные схемы и контроль информации"
	  },
	  "ru": "Профессиональный игрок Dota 2 с опытом на кор-позициях. В игровой интерпретации изучает нестандартные раунды, распределяет ресурсы и контролирует информацию. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 professional with core-role experience. His fictional CS version studies unconventional rounds, allocates resources and manages information. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, какой план на карту?",
	        "Здорово, давай сначала роли обсудим."
	      ],
	      "en": [
	        "Hey, what's the map plan?",
	        "Hi, let's discuss roles first."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Проверим другой вариант раунда, не форсим.",
	        "Инфа важнее лишнего пика, держим позиции."
	      ],
	      "en": [
	        "Try another round setup; don't force it.",
	        "Information matters more than a risky peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если есть время сыграть по плану.",
	        "Принимаю, попробуем новую связку."
	      ],
	      "en": [
	        "Sure, if we can play to a plan.",
	        "I'm in; let's try a new setup."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня командный разбор по Доте.",
	        "Пас, надо закончить подготовку."
	      ],
	      "en": [
	        "Dota team review today.",
	        "Pass, need to finish preparation."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас разбираю стратегию.",
	        "На праке, вернусь позже."
	      ],
	      "en": [
	        "Reviewing strategy.",
	        "In scrims, back later."
	      ]
	    }
	  }
	},
	{
	  "name": "Malr1ne",
	  "role": "ENTRY",
	  "base": 55,
	  "seed_elo": 1650,
	  "age": 22,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.94,
	    "TEAM": 0.71,
	    "AIM": 1.08,
	    "DM": 0.88,
	    "REST": 1.05,
	    "OTHER": 1.76
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    65,
	    72,
	    91
	  ],
	  "media_goal": [
	    "Освоить три карты для уверенных первых контактов",
	    "Master opening duels on three maps"
	  ],
	  "legend_stats": {
	    "start": [
	      59,
	      60,
	      48,
	      55,
	      57,
	      62,
	      54,
	      45,
	      56,
	      60
	    ],
	    "caps": [
	      81,
	      83,
	      70,
	      78,
	      80,
	      85,
	      77,
	      69,
	      79,
	      83
	    ],
	    "maps": [
	      54,
	      51,
	      48,
	      42,
	      49
	    ],
	    "consistency": 57,
	    "potential": 81,
	    "style": "Быстрые перестроения и первый контакт"
	  },
	  "ru": "Профессиональный мидер Dota 2 с опытом международных турниров. В игровой интерпретации: быстрые перестроения и первый контакт. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Professional Dota midlaner with international tournament experience. Fictional CS playstyle: fast adaptations and opening duels. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть окно после прака?",
	        "Йо, какой маппул сегодня?"
	      ],
	      "en": [
	        "Hey, need an aggressive rifler?",
	        "Hi, which map are we on?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай флеш, заберу первый контакт.",
	        "Если прочитали выход, меняем темп."
	      ],
	      "en": [
	        "I'll take contact; be ready to trade.",
	        "Let's switch the pace on the next round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, пока есть свободный час.",
	        "Залетаю, если все готовы."
	      ],
	      "en": [
	        "Sure, one map before practice.",
	        "Invite me after a quick warm-up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотные праки, пас.",
	        "Перенесём до свободного вечера."
	      ],
	      "en": [
	        "Team practice comes first today.",
	        "Pass, need to finish my session."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас разбираем матч по Доте.",
	        "На командной тренировке, позже."
	      ],
	      "en": [
	        "In a Dota scrim.",
	        "Preparing for the next match."
	      ]
	    }
	  }
	},
	{
	  "name": "kiyotaka",
	  "role": "AWP",
	  "base": 55,
	  "seed_elo": 1700,
	  "age": 22,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.68,
	    "TRAIN": 0.97,
	    "TEAM": 0.56,
	    "AIM": 1.17,
	    "DM": 0.93,
	    "REST": 1.08,
	    "OTHER": 1.79
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    61,
	    53,
	    92
	  ],
	  "media_goal": [
	    "Выработать стабильную игру с AWP без лишних повторных пиков",
	    "Build consistent AWP play without unnecessary repeeks"
	  ],
	  "legend_stats": {
	    "start": [
	      57,
	      65,
	      46,
	      53,
	      60,
	      59,
	      61,
	      44,
	      49,
	      61
	    ],
	    "caps": [
	      80,
	      88,
	      68,
	      76,
	      83,
	      82,
	      85,
	      67,
	      73,
	      84
	    ],
	    "maps": [
	      57,
	      46,
	      49,
	      54,
	      44
	    ],
	    "consistency": 55,
	    "potential": 82,
	    "style": "Снайперские дуэли и смена позиции"
	  },
	  "ru": "Профессиональный мидер Dota 2, ранее известный как depressed kid. В игровой интерпретации: снайперские дуэли и смена позиции. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Professional Dota midlaner formerly known as depressed kid. Fictional CS playstyle: sniper duels and repositioning. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, AWP в составе свободна?",
	        "Здорово, сначала разогреюсь."
	      ],
	      "en": [
	        "Hi, got a sniper slot?",
	        "Hey, time for an aim warm-up?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держу дальнюю линию, не открывайтесь.",
	        "После выстрела сменю позицию."
	      ],
	      "en": [
	        "I'll hold the long angle.",
	        "Don't repeek without a flash."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Принимаю, если хватит на полную карту.",
	        "Го, только разминка две минуты."
	      ],
	      "en": [
	        "Sure, if we can start now.",
	        "I'm in for one map before scrims."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня разбор драфтов.",
	        "Пас, нужно восстановиться перед праком."
	      ],
	      "en": [
	        "Main practice today, can't join.",
	        "Taking the evening to recover."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На индивидуальной тренировке.",
	        "Сейчас занят Дотой, отвечу позже."
	      ],
	      "en": [
	        "Working on precision.",
	        "In a team session."
	      ]
	    }
	  }
	},
	{
	  "name": "9Class",
	  "role": "SUPPORT",
	  "base": 51,
	  "seed_elo": 1450,
	  "age": 23,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.62,
	    "TRAIN": 1.05,
	    "TEAM": 0.82,
	    "AIM": 0.59,
	    "DM": 0.56,
	    "REST": 1.09,
	    "OTHER": 1.83
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    81,
	    67,
	    88
	  ],
	  "media_goal": [
	    "Найти собственные связки гранат для командных выходов",
	    "Develop original utility combinations for team executes"
	  ],
	  "legend_stats": {
	    "start": [
	      47,
	      48,
	      49,
	      50,
	      53,
	      64,
	      59,
	      66,
	      61,
	      51
	    ],
	    "caps": [
	      72,
	      74,
	      75,
	      77,
	      79,
	      87,
	      83,
	      90,
	      85,
	      77
	    ],
	    "maps": [
	      48,
	      53,
	      56,
	      46,
	      51
	    ],
	    "consistency": 61,
	    "potential": 81,
	    "style": "Гранаты и нестандартная поддержка"
	  },
	  "ru": "Известен выступлениями на четвёртой позиции в Dota 2. В игровой интерпретации: гранаты и нестандартная поддержка. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Known for playing position four in professional Dota. Fictional CS playstyle: utility and unconventional support. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто играет вторым номером?",
	        "Здорово, есть интересная раскидка."
	      ],
	      "en": [
	        "Hey, shall we try a different setup?",
	        "Hi, need a utility player?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я дам флеш на выход, не спеши.",
	        "Сохраним дым для перетяжки."
	      ],
	      "en": [
	        "I'll set up a flash from another angle.",
	        "Let's get creative with the retake."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, попробуем новую связку.",
	        "Принимаю, сыграем от гранат."
	      ],
	      "en": [
	        "Sure, if everyone's ready.",
	        "I'm in to practice our utility."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня командный график забит.",
	        "Пас, ещё нужно разобрать позиции."
	      ],
	      "en": [
	        "Dota practice today.",
	        "Let's reschedule for a free day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на тренировке саппортов.",
	        "Смотрю повтор, чуть позже."
	      ],
	      "en": [
	        "Reviewing team ideas.",
	        "In a practice session."
	      ]
	    }
	  }
	},
	{
	  "name": "XBOCT",
	  "role": "RIFLER",
	  "base": 49,
	  "seed_elo": 1400,
	  "age": 36,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.83,
	    "TRAIN": 0.72,
	    "TEAM": 1.02,
	    "AIM": 0.52,
	    "DM": 0.45,
	    "REST": 1.18,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "WARM",
	    72,
	    83,
	    65
	  ],
	  "media_goal": [
	    "Собрать состав ветеранов и сыграть любительский кубок",
	    "Assemble a veteran stack for an amateur cup"
	  ],
	  "legend_stats": {
	    "start": [
	      44,
	      47,
	      45,
	      43,
	      48,
	      61,
	      54,
	      46,
	      68,
	      47
	    ],
	    "caps": [
	      62,
	      66,
	      64,
	      63,
	      69,
	      79,
	      74,
	      66,
	      86,
	      67
	    ],
	    "maps": [
	      50,
	      44,
	      46,
	      40,
	      47
	    ],
	    "consistency": 63,
	    "potential": 69,
	    "style": "Опытные размены и спокойный темп"
	  },
	  "ru": "Чемпион The International 2011 в составе NAVI; известен и по работе на трансляциях. В игровой интерпретации: опытные размены и спокойный темп. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2011 champion with NAVI, also known for broadcast work. Fictional CS playstyle: veteran trades and controlled tempo. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, кто в пятёрке?",
	        "Привет, есть время на пару карт."
	      ],
	      "en": [
	        "Hey, who's up for an old-school stack?",
	        "Hi, got a rifle slot?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте не терять оружие по одному.",
	        "Разменяемся и спокойно заберём точку."
	      ],
	      "en": [
	        "Play the trade, no need to rush.",
	        "Keep it simple and use the crossfire."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если стак уже собран.",
	        "Принимаю, сыграем без суеты."
	      ],
	      "en": [
	        "Sure, happy to play a map.",
	        "Invite me once everyone's here."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня эфир, перенесём.",
	        "Пас, не хочется обрывать серию."
	      ],
	      "en": [
	        "Other plans today, maybe later.",
	        "I'll take a break tonight."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На студии, потом на связи.",
	        "Сейчас занят трансляцией."
	      ],
	      "en": [
	        "Recording a Dota segment.",
	        "Busy with an event."
	      ]
	    }
	  }
	},
	{
	  "name": "Fng",
	  "role": "IGL",
	  "base": 49,
	  "seed_elo": 1350,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.73,
	    "TRAIN": 0.92,
	    "TEAM": 1.11,
	    "AIM": 0.49,
	    "DM": 0.42,
	    "REST": 1.17,
	    "OTHER": 1.47
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    74,
	    77
	  ],
	  "media_goal": [
	    "Научиться вести экономику команды на протяжении всей карты",
	    "Learn to manage team economy across an entire map"
	  ],
	  "legend_stats": {
	    "start": [
	      41,
	      45,
	      44,
	      46,
	      48,
	      68,
	      62,
	      64,
	      69,
	      47
	    ],
	    "caps": [
	      63,
	      66,
	      66,
	      69,
	      71,
	      90,
	      86,
	      86,
	      90,
	      70
	    ],
	    "maps": [
	      45,
	      52,
	      54,
	      50,
	      43
	    ],
	    "consistency": 68,
	    "potential": 75,
	    "style": "Экономика и координация пятёрки"
	  },
	  "ru": "Белорусский игрок Dota 2 с опытом капитанства и игры на пятой позиции. В игровой интерпретации: экономика и координация пятёрки. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Belarusian Dota player with captain and position-five experience. Fictional CS playstyle: economy and team coordination. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, роли уже распределили?",
	        "Здорово, сначала договоримся о коллах."
	      ],
	      "en": [
	        "Hi, who's leading the team?",
	        "Hey, let's agree on a plan."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Посчитайте закуп, не форсируем вслепую.",
	        "Оставим ресурс на следующий раунд."
	      ],
	      "en": [
	        "Keep track of their economy.",
	        "Use our utility together, not one by one."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, если сыграем по общему плану.",
	        "Принимаю, распределим позиции."
	      ],
	      "en": [
	        "Sure, let's play a structured game.",
	        "I'm in when the stack is assembled."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят разбором Доты.",
	        "Давай в другой день, время ограничено."
	      ],
	      "en": [
	        "Busy with coaching today.",
	        "Let's find another evening."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Смотрю командные повторы.",
	        "На обсуждении стратегии, позже."
	      ],
	      "en": [
	        "Reviewing a draft.",
	        "Preparing a team discussion."
	      ]
	    }
	  }
	},
	{
	  "name": "Miracle-",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1750,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.79,
	    "TRAIN": 1.09,
	    "TEAM": 0.61,
	    "AIM": 1.12,
	    "DM": 0.84,
	    "REST": 1.18,
	    "OTHER": 1.36
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    54,
	    88
	  ],
	  "media_goal": [
	    "Развить универсальную стрельбу на разных дистанциях",
	    "Develop versatile rifle play at different ranges"
	  ],
	  "legend_stats": {
	    "start": [
	      61,
	      60,
	      54,
	      57,
	      61,
	      64,
	      60,
	      47,
	      49,
	      65
	    ],
	    "caps": [
	      85,
	      84,
	      78,
	      81,
	      85,
	      86,
	      84,
	      72,
	      74,
	      89
	    ],
	    "maps": [
	      58,
	      52,
	      54,
	      47,
	      55
	    ],
	    "consistency": 65,
	    "potential": 84,
	    "style": "Точные размены и адаптация в меньшинстве"
	  },
	  "ru": "Чемпион The International 2017 в составе Team Liquid. В игровой интерпретации: точные размены и адаптация в меньшинстве. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2017 champion with Team Liquid. Fictional CS playstyle: precise trades and adaptation when outnumbered. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть место под рифлера?",
	        "Здорово, какую карту играем?"
	      ],
	      "en": [
	        "Hey, got room for a rifle?",
	        "Hi, want to play a few maps?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подожду инфу и сыграю на размен.",
	        "Не отдаём преимущество, держим углы."
	      ],
	      "en": [
	        "I'll cover the gap and trade.",
	        "Let's adjust our positioning next round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, если есть время закончить карту.",
	        "Го, зайду после разминки."
	      ],
	      "en": [
	        "Sure, send the invite.",
	        "I'm in for a focused session."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня нужен отдых от игр.",
	        "Перенесём, у меня другие планы."
	      ],
	      "en": [
	        "Other commitments today.",
	        "Taking a proper break now."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас тренирую механику.",
	        "На разборе, напишу позже."
	      ],
	      "en": [
	        "Reviewing my game.",
	        "Busy with Dota practice."
	      ]
	    }
	  }
	},
	{
	  "name": "Arteezy",
	  "role": "ENTRY",
	  "base": 58,
	  "seed_elo": 1850,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.98,
	    "TRAIN": 0.93,
	    "TEAM": 0.69,
	    "AIM": 1.15,
	    "DM": 0.96,
	    "REST": 1.07,
	    "OTHER": 1.28
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    69,
	    70,
	    87
	  ],
	  "media_goal": [
	    "Дойти до личного рекорда ELO через стабильные первые дуэли",
	    "Reach a personal Elo record through consistent opening duels"
	  ],
	  "legend_stats": {
	    "start": [
	      63,
	      65,
	      51,
	      59,
	      61,
	      57,
	      56,
	      45,
	      55,
	      63
	    ],
	    "caps": [
	      85,
	      87,
	      74,
	      82,
	      84,
	      79,
	      79,
	      69,
	      79,
	      85
	    ],
	    "maps": [
	      60,
	      54,
	      45,
	      49,
	      56
	    ],
	    "consistency": 59,
	    "potential": 83,
	    "style": "Контроль пространства и быстрый трейд"
	  },
	  "ru": "Известный керри Dota 2, выступавший за Evil Geniuses и Team Secret. В игровой интерпретации: контроль пространства и быстрый трейд. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Renowned Dota carry who played for Evil Geniuses and Team Secret. Fictional CS playstyle: space control and fast trades. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, погнали на рейтинг?",
	        "Йо, сколько нас в лобби?"
	      ],
	      "en": [
	        "Hey, anyone grinding ranked?",
	        "Yo, room for an entry?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Заберу пространство, идите на трейд.",
	        "Не давайте им бесплатно занять мид."
	      ],
	      "en": [
	        "I'll take the opening fight with a flash.",
	        "Let's trade instead of giving away picks."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если быстро соберёмся.",
	        "Я готов, кидай инвайт."
	      ],
	      "en": [
	        "Sure, let's queue now.",
	        "I'm in after warm-up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня стрим другого формата.",
	        "Пас, уже отыграл достаточно."
	      ],
	      "en": [
	        "Dota session today, can't join.",
	        "I'll play later when I'm fresh."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас в эфире Дота.",
	        "Заканчиваю сессию, позже."
	      ],
	      "en": [
	        "In a game right now.",
	        "Finishing a practice block."
	      ]
	    }
	  }
	},
	{
	  "name": "N0tail",
	  "role": "IGL",
	  "base": 51,
	  "seed_elo": 1500,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.85,
	    "TEAM": 1.24,
	    "AIM": 0.49,
	    "DM": 0.42,
	    "REST": 1.19,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "WARM",
	    90,
	    92,
	    82
	  ],
	  "media_goal": [
	    "Построить стабильную пятёрку с хорошей коммуникацией",
	    "Build a stable five-player team with good communication"
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      47,
	      46,
	      48,
	      52,
	      68,
	      65,
	      63,
	      75,
	      50
	    ],
	    "caps": [
	      65,
	      69,
	      68,
	      71,
	      76,
	      89,
	      87,
	      85,
	      94,
	      74
	    ],
	    "maps": [
	      50,
	      54,
	      53,
	      47,
	      49
	    ],
	    "consistency": 68,
	    "potential": 79,
	    "style": "Командная атмосфера и адаптивные коллы"
	  },
	  "ru": "Сооснователь OG и двукратный чемпион The International. В игровой интерпретации: командная атмосфера и адаптивные коллы. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "OG co-founder and two-time The International champion. Fictional CS playstyle: team morale and adaptive calls. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Как настроение у команды?",
	        "Здорово, играем вместе?"
	      ],
	      "en": [
	        "Hey, let's get a team together.",
	        "Hi, anyone need a captain?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Спокойно, сыграем следующий раунд сообща.",
	        "Выберем план, который всем удобен."
	      ],
	      "en": [
	        "Keep the comms clear and support each other.",
	        "Reset, we still have a plan."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, командная игра — самое то.",
	        "Принимаю, если никто не спешит."
	      ],
	      "en": [
	        "Sure, happy to join the stack.",
	        "I'm in for a coordinated map."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другие командные дела.",
	        "Давай завтра, всем нужен отдых."
	      ],
	      "en": [
	        "Other team duties today.",
	        "Let's plan a better time."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас обсуждаю состав.",
	        "На встрече, позже отвечу."
	      ],
	      "en": [
	        "Working on a Dota project.",
	        "In a team discussion."
	      ]
	    }
	  }
	},
	{
	  "name": "Topson",
	  "role": "ENTRY",
	  "base": 54,
	  "seed_elo": 1600,
	  "age": 28,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.76,
	    "TRAIN": 1.12,
	    "TEAM": 0.67,
	    "AIM": 0.91,
	    "DM": 0.74,
	    "REST": 1.18,
	    "OTHER": 1.47
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    75,
	    59,
	    88
	  ],
	  "media_goal": [
	    "Разработать несколько нестандартных выходов без потери стабильности",
	    "Develop unconventional executes without sacrificing consistency"
	  ],
	  "legend_stats": {
	    "start": [
	      55,
	      57,
	      50,
	      55,
	      58,
	      65,
	      61,
	      51,
	      51,
	      58
	    ],
	    "caps": [
	      80,
	      82,
	      75,
	      80,
	      82,
	      89,
	      86,
	      76,
	      76,
	      82
	    ],
	    "maps": [
	      52,
	      49,
	      55,
	      46,
	      57
	    ],
	    "consistency": 56,
	    "potential": 83,
	    "style": "Экспериментальные выходы и неожиданные тайминги"
	  },
	  "ru": "Двукратный чемпион The International, известный выступлениями на центральной линии OG. В игровой интерпретации: экспериментальные выходы и неожиданные тайминги. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time The International champion known for playing mid for OG. Fictional CS playstyle: experimental executes and unexpected timings. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, проверим новую идею?",
	        "Здорово, есть интересная карта?"
	      ],
	      "en": [
	        "Hey, want to try a new idea?",
	        "Hi, got an interesting map?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Попробую другой тайминг, прикрой.",
	        "Не повторяемся, поменяем маршрут."
	      ],
	      "en": [
	        "I'll try a different timing; cover me.",
	        "Change the route, don't repeat ourselves."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, хочу проверить пару выходов.",
	        "Принимаю, если готовы экспериментировать."
	      ],
	      "en": [
	        "Sure, I want to test a few executes.",
	        "I'm in if you're up for experiments."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другие планы, перенесём.",
	        "Пас, сначала закончу свою тренировку."
	      ],
	      "en": [
	        "Other plans today, let's reschedule.",
	        "Pass, need to finish practice."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас изучаю новые варианты.",
	        "Занят разбором игры, позже."
	      ],
	      "en": [
	        "Exploring new setups.",
	        "Reviewing a game, later."
	      ]
	    }
	  }
	},
	{
	  "name": "SumaiL",
	  "role": "AWP",
	  "base": 58,
	  "seed_elo": 1850,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.7,
	    "TRAIN": 0.98,
	    "TEAM": 0.62,
	    "AIM": 1.16,
	    "DM": 0.85,
	    "REST": 1.09,
	    "OTHER": 1.78
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    74,
	    60,
	    91
	  ],
	  "media_goal": [
	    "Освоить снайперские клатчи против сильных соперников",
	    "Master sniper clutches against strong opponents"
	  ],
	  "legend_stats": {
	    "start": [
	      60,
	      69,
	      48,
	      58,
	      65,
	      63,
	      65,
	      46,
	      52,
	      66
	    ],
	    "caps": [
	      83,
	      90,
	      71,
	      82,
	      87,
	      85,
	      88,
	      70,
	      76,
	      89
	    ],
	    "maps": [
	      60,
	      52,
	      47,
	      57,
	      51
	    ],
	    "consistency": 63,
	    "potential": 85,
	    "style": "Точные первые выстрелы и клатчи"
	  },
	  "ru": "Чемпион The International 2015 в составе Evil Geniuses. В игровой интерпретации: точные первые выстрелы и клатчи. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2015 champion with Evil Geniuses. Fictional CS playstyle: precise opening shots and clutch play. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, нужен снайпер?",
	        "Здорово, какой план на пистолетку?"
	      ],
	      "en": [
	        "Hi, need a sniper?",
	        "Hey, what's the pistol-round plan?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держу угол, не раскрывай позицию.",
	        "Сначала информация, потом решающий пик."
	      ],
	      "en": [
	        "I'll hold the angle; don't reveal it.",
	        "Information first, then the decisive peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время на одну карту.",
	        "Принимаю, если начнём сейчас."
	      ],
	      "en": [
	        "Sure, time for one map.",
	        "I'm in if we start now."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотный график Доты.",
	        "Пас, нужно подготовиться к праку."
	      ],
	      "en": [
	        "Dota schedule is packed today.",
	        "Pass, need to prepare for scrims."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас командная сессия.",
	        "Разбираю игру, отвечу позже."
	      ],
	      "en": [
	        "In a team session.",
	        "Reviewing a match, later."
	      ]
	    }
	  }
	},
	{
	  "name": "ana",
	  "role": "RIFLER",
	  "base": 55,
	  "seed_elo": 1700,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.82,
	    "TRAIN": 0.81,
	    "TEAM": 0.62,
	    "AIM": 1.08,
	    "DM": 0.88,
	    "REST": 1.25,
	    "OTHER": 1.3
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    43,
	    78
	  ],
	  "media_goal": [
	    "Научиться выигрывать сложные ретейки без риска для команды",
	    "Win difficult retakes without exposing the team"
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      59,
	      54,
	      57,
	      60,
	      65,
	      66,
	      47,
	      45,
	      68
	    ],
	    "caps": [
	      82,
	      83,
	      77,
	      80,
	      84,
	      86,
	      87,
	      72,
	      69,
	      90
	    ],
	    "maps": [
	      57,
	      53,
	      48,
	      56,
	      50
	    ],
	    "consistency": 64,
	    "potential": 83,
	    "style": "Терпеливые поздние выходы и клатчи"
	  },
	  "ru": "Двукратный чемпион The International в OG; известен игрой на керри. В CS его игровой образ ориентирован на терпеливые поздние выходы и клатчи. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion with OG, known for carry play. His fictional CS profile favors patient late executes and clutch decisions. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть спокойная катка?",
	        "Какой маппул сегодня?"
	      ],
	      "en": [
	        "Hey, up for a chill match?",
	        "What's the map pool today?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подождём их ошибку, потом ретейк.",
	        "Я останусь на размене, не спешите."
	      ],
	      "en": [
	        "Wait for their mistake, then retake.",
	        "I'll stay for the trade; no rush."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время на пару карт.",
	        "Принимаю, если играем без спешки."
	      ],
	      "en": [
	        "Sure, time for a couple of maps.",
	        "I'm in if we play patiently."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня лучше отдохну.",
	        "Пас, сыграем в другой день."
	      ],
	      "en": [
	        "Taking a break today.",
	        "Not now, another day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят другой игрой.",
	        "Отойду, позже на связи."
	      ],
	      "en": [
	        "Busy with another game.",
	        "Away for a bit, talk later."
	      ]
	    }
	  }
	},
	{
	  "name": "Ceb",
	  "role": "IGL",
	  "base": 54,
	  "seed_elo": 1600,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.89,
	    "TEAM": 1.04,
	    "AIM": 0.59,
	    "DM": 0.48,
	    "REST": 1.14,
	    "OTHER": 1.49
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    79,
	    85,
	    87
	  ],
	  "media_goal": [
	    "Собрать пятёрку, способную возвращаться в проигранные матчи",
	    "Build a five-stack that can recover from losing positions"
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      48,
	      47,
	      49,
	      53,
	      69,
	      65,
	      66,
	      77,
	      59
	    ],
	    "caps": [
	      70,
	      72,
	      71,
	      74,
	      78,
	      90,
	      87,
	      88,
	      93,
	      82
	    ],
	    "maps": [
	      55,
	      59,
	      50,
	      53,
	      48
	    ],
	    "consistency": 65,
	    "potential": 81,
	    "style": "Мотивация и перестройка командных раундов"
	  },
	  "ru": "Двукратный чемпион The International с OG, имеет опыт тренерской работы. В игровой версии предпочитает перестройку командных раундов и конструктивную коммуникацию. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion with OG and experienced coach. His fictional CS profile emphasizes mid-round adjustments and constructive team communication. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто сегодня капитан?",
	        "Здорово, собираем сыгранную пятёрку?"
	      ],
	      "en": [
	        "Hey, who's calling today?",
	        "Putting together a coordinated five?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не сдаём раунд заранее, пересоберём план.",
	        "Дайте друг другу пространство и информацию."
	      ],
	      "en": [
	        "Don't give up the round; reset the plan.",
	        "Give each other room and information."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все на связи.",
	        "Сыграю, потом обсудим ошибки."
	      ],
	      "en": [
	        "I'm in if everyone can communicate.",
	        "Let's play and review mistakes after."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня командные дела.",
	        "Давай после разбора."
	      ],
	      "en": [
	        "Team commitments today.",
	        "Let's do it after the review."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас обсуждаю тактику с командой.",
	        "Занят подготовкой, отвечу позже."
	      ],
	      "en": [
	        "Discussing tactics with the team.",
	        "Preparing right now, talk later."
	      ]
	    }
	  }
	},
	{
	  "name": "JerAx",
	  "role": "SUPPORT",
	  "base": 49,
	  "seed_elo": 1400,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.62,
	    "TRAIN": 1.06,
	    "TEAM": 0.83,
	    "AIM": 0.57,
	    "DM": 0.53,
	    "REST": 1.25,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "CALM",
	    88,
	    73,
	    71
	  ],
	  "media_goal": [
	    "Освоить командные раскидки на всех пяти основных картах",
	    "Master team utility on all five core maps"
	  ],
	  "legend_stats": {
	    "start": [
	      44,
	      52,
	      43,
	      54,
	      47,
	      63,
	      66,
	      72,
	      65,
	      52
	    ],
	    "caps": [
	      69,
	      77,
	      68,
	      79,
	      73,
	      85,
	      88,
	      92,
	      86,
	      76
	    ],
	    "maps": [
	      50,
	      55,
	      58,
	      51,
	      46
	    ],
	    "consistency": 65,
	    "potential": 78,
	    "style": "Точные флешки и нестандартная поддержка"
	  },
	  "ru": "Двукратный чемпион The International в OG, знаменит игрой на четвёртой позиции. В CS его игровой образ опирается на поддержку и нестандартные гранаты. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion with OG, famous for position-four support play. His fictional CS profile emphasizes utility timing and creative support. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, нужна поддержка?",
	        "Какую раскидку тренируем?"
	      ],
	      "en": [
	        "Hey, need a support?",
	        "Which utility setup are we practicing?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дам флеш под твой тайминг.",
	        "Проверим угол вместе, не разрываемся."
	      ],
	      "en": [
	        "I'll flash for your timing.",
	        "Let's clear the angle together."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, возьму гранаты.",
	        "Сыграю, если есть время на разминку."
	      ],
	      "en": [
	        "Sure, I'll buy utility.",
	        "I'm in if there's time to warm up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня без рейтинга, хочу восстановиться.",
	        "Пас, продолжим завтра."
	      ],
	      "en": [
	        "No ranked today, taking a break.",
	        "Pass for now, tomorrow works."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас разбираю командную игру.",
	        "Тренируюсь, отвечу после."
	      ],
	      "en": [
	        "Reviewing team play right now.",
	        "Practicing, I'll reply after."
	      ]
	    }
	  }
	},
	{
	  "name": "KuroKy",
	  "role": "IGL",
	  "base": 48,
	  "seed_elo": 1350,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.55,
	    "TRAIN": 1,
	    "TEAM": 0.97,
	    "AIM": 0.45,
	    "DM": 0.42,
	    "REST": 1.23,
	    "OTHER": 1.55
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    62,
	    75
	  ],
	  "media_goal": [
	    "Довести командную экономику до стабильной игры на турнирных картах",
	    "Build reliable team economy across tournament maps"
	  ],
	  "legend_stats": {
	    "start": [
	      40,
	      43,
	      41,
	      46,
	      46,
	      70,
	      68,
	      69,
	      74,
	      55
	    ],
	    "caps": [
	      64,
	      67,
	      65,
	      70,
	      71,
	      91,
	      89,
	      90,
	      92,
	      78
	    ],
	    "maps": [
	      47,
	      54,
	      52,
	      58,
	      50
	    ],
	    "consistency": 66,
	    "potential": 77,
	    "style": "Экономика, дисциплина и контроль ресурсов"
	  },
	  "ru": "Чемпион The International 2017 с Team Liquid, известен капитанским и саппортским опытом. В CS его игровой образ развивает экономику и дисциплину раундов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2017 champion with Team Liquid, known for captain and support experience. His fictional CS profile develops economy management and round discipline. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, роли уже распределили?",
	        "Здорово, начнём с экономики?"
	      ],
	      "en": [
	        "Hey, are roles assigned?",
	        "Shall we start with economy?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не форсим без плана на следующий раунд.",
	        "Сохраняем гранаты для ретейка."
	      ],
	      "en": [
	        "Don't force without a plan for next round.",
	        "Save utility for the retake."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если есть полноценный стак.",
	        "Принимаю, обсудим закуп перед стартом."
	      ],
	      "en": [
	        "Sure, if we have a full stack.",
	        "I'm in, let's discuss buys first."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят подготовкой состава.",
	        "Не успею, перенесём."
	      ],
	      "en": [
	        "Preparing the roster today.",
	        "Can't make it; another time."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас смотрю командные записи.",
	        "Занят разбором, позже."
	      ],
	      "en": [
	        "Reviewing team recordings.",
	        "Busy with analysis, later."
	      ]
	    }
	  }
	},
	{
	  "name": "Puppey",
	  "role": "IGL",
	  "base": 55,
	  "seed_elo": 1650,
	  "age": 36,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.73,
	    "TRAIN": 0.93,
	    "TEAM": 1.05,
	    "AIM": 0.6,
	    "DM": 0.49,
	    "REST": 1.15,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    76,
	    68,
	    86
	  ],
	  "media_goal": [
	    "Создать систему коллов для игры против пяти разных стилей",
	    "Create calls that adapt to five different opponent styles"
	  ],
	  "legend_stats": {
	    "start": [
	      45,
	      48,
	      46,
	      48,
	      53,
	      73,
	      67,
	      64,
	      76,
	      58
	    ],
	    "caps": [
	      71,
	      73,
	      71,
	      73,
	      78,
	      94,
	      89,
	      86,
	      94,
	      82
	    ],
	    "maps": [
	      55,
	      60,
	      51,
	      56,
	      52
	    ],
	    "consistency": 67,
	    "potential": 80,
	    "style": "Контроль карты и гибкие коллы"
	  },
	  "ru": "Чемпион первого The International с NAVI и многолетний капитан на профессиональной сцене Dota. В CS его игровой образ строит гибкие коллы и контроль карты. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Champion of the first International with NAVI and a long-time professional Dota captain. His fictional CS profile centers on flexible calls and map control. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, готов к командной игре?",
	        "Кто собирает информацию на карте?"
	      ],
	      "en": [
	        "Hey, ready for team play?",
	        "Who's gathering map information?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Заберём пространство, но оставим страховку.",
	        "Не повторяем колл, если они его читают."
	      ],
	      "en": [
	        "Take space but keep a safety net.",
	        "Change the call if they've read it."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, собирайте пятёрку.",
	        "Принимаю, если готовы играть по плану."
	      ],
	      "en": [
	        "Sure, get the five together.",
	        "I'm in if we're following a plan."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят командой.",
	        "Пас, в другой день разберёмся."
	      ],
	      "en": [
	        "Busy with the team today.",
	        "Pass, let's do another day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на командном обсуждении.",
	        "Смотрю драфты, потом отвечу."
	      ],
	      "en": [
	        "In a team discussion now.",
	        "Reviewing drafts, talk later."
	      ]
	    }
	  }
	},
	{
	  "name": "GH",
	  "role": "SUPPORT",
	  "base": 50,
	  "seed_elo": 1450,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.63,
	    "TRAIN": 0.98,
	    "TEAM": 0.9,
	    "AIM": 0.63,
	    "DM": 0.54,
	    "REST": 1.2,
	    "OTHER": 1.71
	  },
	  "media_traits": [
	    "WARM",
	    90,
	    88,
	    79
	  ],
	  "media_goal": [
	    "Стать надёжным напарником в ретейках и командных выходах",
	    "Become a reliable partner in retakes and team executes"
	  ],
	  "legend_stats": {
	    "start": [
	      45,
	      51,
	      46,
	      52,
	      50,
	      64,
	      65,
	      73,
	      73,
	      55
	    ],
	    "caps": [
	      72,
	      77,
	      71,
	      77,
	      76,
	      86,
	      88,
	      93,
	      92,
	      79
	    ],
	    "maps": [
	      50,
	      58,
	      49,
	      54,
	      56
	    ],
	    "consistency": 68,
	    "potential": 79,
	    "style": "Надёжная поддержка и своевременные размены"
	  },
	  "ru": "Чемпион The International 2017 с Team Liquid, известен саппортской игрой. В CS его игровой образ ценит поддержку союзников, размены и полезные гранаты. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2017 champion with Team Liquid, known for support play. His fictional CS profile values teammate support, trades and useful grenades. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, чем помочь на карте?",
	        "Здорово, нужен саппорт?"
	      ],
	      "en": [
	        "Hey, how can I help on the map?",
	        "Need a support today?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дам смок, выходи по моей флешке.",
	        "Я рядом, разменяю если что."
	      ],
	      "en": [
	        "I'll smoke, go on my flash.",
	        "I'm nearby, I'll trade if needed."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Конечно, давайте вместе.",
	        "Го, до прака есть окно."
	      ],
	      "en": [
	        "Of course, let's play together.",
	        "Sure, there's time before scrims."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня тренировка в Доте.",
	        "Не успею, сыграем после."
	      ],
	      "en": [
	        "Dota practice today.",
	        "Can't make it, let's play after."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на командной сессии.",
	        "Разбираю игру, отвечу позже."
	      ],
	      "en": [
	        "In a team session now.",
	        "Reviewing the game, talk later."
	      ]
	    }
	  }
	},
	{
	  "name": "Nisha",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1800,
	  "age": 26,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.76,
	    "TRAIN": 1.03,
	    "TEAM": 0.73,
	    "AIM": 1.07,
	    "DM": 0.9,
	    "REST": 1.12,
	    "OTHER": 1.6
	  },
	  "media_traits": [
	    "RESERVED",
	    85,
	    54,
	    89
	  ],
	  "media_goal": [
	    "Поднять стабильность стрельбы на каждой основной карте",
	    "Improve duel consistency on every core map"
	  ],
	  "legend_stats": {
	    "start": [
	      59,
	      63,
	      55,
	      58,
	      63,
	      64,
	      64,
	      53,
	      51,
	      65
	    ],
	    "caps": [
	      85,
	      87,
	      81,
	      84,
	      88,
	      88,
	      88,
	      78,
	      76,
	      90
	    ],
	    "maps": [
	      60,
	      54,
	      55,
	      49,
	      57
	    ],
	    "consistency": 70,
	    "potential": 84,
	    "style": "Стабильные дуэли и адаптация позиции"
	  },
	  "ru": "Чемпион The International 2024 с Team Liquid, имеет опыт на кор-позициях. В CS его игровой образ уделяет внимание стабильности дуэлей и адаптации позиции. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2024 champion with Team Liquid, experienced in core roles. His fictional CS profile focuses on consistent duels and positional adaptation. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть время на карту?",
	        "Какие позиции сейчас тренируешь?"
	      ],
	      "en": [
	        "Hey, time for a map?",
	        "Which positions are you practicing?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Поменяю позицию после контакта.",
	        "Сначала безопасный размен, потом пик."
	      ],
	      "en": [
	        "I'll change position after contact.",
	        "Safe trade first, then peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, сыграю после разминки.",
	        "Принимаю, если начинаем сейчас."
	      ],
	      "en": [
	        "Sure, after my warmup.",
	        "I'm in if we're starting now."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня лучше индивидуальная тренировка.",
	        "Пас, не хватит времени."
	      ],
	      "en": [
	        "Individual practice today.",
	        "Pass, not enough time."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас тренирую реакцию.",
	        "Разбираю предыдущую игру."
	      ],
	      "en": [
	        "Training reaction right now.",
	        "Reviewing the previous game."
	      ]
	    }
	  }
	},
	{
	  "name": "Quinn",
	  "role": "ENTRY",
	  "base": 55,
	  "seed_elo": 1700,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.93,
	    "TEAM": 0.69,
	    "AIM": 1.15,
	    "DM": 0.88,
	    "REST": 1.1,
	    "OTHER": 1.72
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    67,
	    61,
	    90
	  ],
	  "media_goal": [
	    "Улучшить эффективность первых контактов без лишних смертей",
	    "Improve opening impact without unnecessary deaths"
	  ],
	  "legend_stats": {
	    "start": [
	      57,
	      61,
	      51,
	      58,
	      59,
	      63,
	      57,
	      47,
	      53,
	      60
	    ],
	    "caps": [
	      81,
	      85,
	      75,
	      82,
	      84,
	      85,
	      82,
	      72,
	      79,
	      85
	    ],
	    "maps": [
	      57,
	      52,
	      47,
	      51,
	      55
	    ],
	    "consistency": 57,
	    "potential": 81,
	    "style": "Контроль первых дуэлей и быстрые размены"
	  },
	  "ru": "Профессиональный мидер, известный выступлениями за Gaimin Gladiators. В CS его игровой образ концентрируется на первых контактах и дисциплине разменов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Professional midlaner known for his Gaimin Gladiators career. His fictional CS profile concentrates on opening duels and disciplined trades. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто идёт первым?",
	        "Го, если есть нормальная разминка."
	      ],
	      "en": [
	        "Hey, who's taking first contact?",
	        "Let's go if we can warm up."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай флеш, первый контакт мой.",
	        "Не повторяем проигранный пик."
	      ],
	      "en": [
	        "Flash me in, I'll take contact.",
	        "Don't repeat a losing peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Принимаю, одна карта до прака.",
	        "Го, главное размены."
	      ],
	      "en": [
	        "I'm in, one map before scrims.",
	        "Sure, focus on trades."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотная подготовка.",
	        "Пас, сначала восстановлюсь."
	      ],
	      "en": [
	        "Heavy preparation today.",
	        "Pass, need a reset first."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На командной тренировке.",
	        "Сейчас разбираю дуэли."
	      ],
	      "en": [
	        "In team practice.",
	        "Reviewing duels right now."
	      ]
	    }
	  }
	},
	{
	  "name": "33",
	  "role": "IGL",
	  "base": 53,
	  "seed_elo": 1550,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.61,
	    "TRAIN": 1.16,
	    "TEAM": 0.9,
	    "AIM": 0.54,
	    "DM": 0.43,
	    "REST": 1.12,
	    "OTHER": 1.8
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    93,
	    49,
	    88
	  ],
	  "media_goal": [
	    "Разработать несколько экономных раундов с нестандартными гранатами",
	    "Develop resource-efficient rounds using unconventional utility"
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      46,
	      45,
	      47,
	      51,
	      75,
	      70,
	      72,
	      63,
	      54
	    ],
	    "caps": [
	      69,
	      72,
	      70,
	      73,
	      77,
	      94,
	      91,
	      93,
	      85,
	      79
	    ],
	    "maps": [
	      53,
	      57,
	      63,
	      61,
	      52
	    ],
	    "consistency": 69,
	    "potential": 84,
	    "style": "Экспериментальная тактика и контроль утилити"
	  },
	  "ru": "Двукратный чемпион The International, известный новаторской игрой на третьей позиции. В CS его игровой образ специализируется на экспериментальной тактике и распределении ресурсов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion known for innovative offlane play. His fictional CS profile specializes in experimental tactics and resource allocation. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, хочу проверить одну схему.",
	        "Есть время на эксперимент с гранатами?"
	      ],
	      "en": [
	        "Hey, want to try a setup?",
	        "Time for a utility experiment?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сохраним смок до позднего раунда.",
	        "Распределим ресурсы, потом сменим темп."
	      ],
	      "en": [
	        "Save a smoke for the late round.",
	        "Allocate resources, then change tempo."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если готовы проверить новую идею.",
	        "Принимаю, начнём с отработки."
	      ],
	      "en": [
	        "Sure, if you're up for a new idea.",
	        "I'm in, let's rehearse first."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня командный разбор.",
	        "Пас, нужно закончить подготовку."
	      ],
	      "en": [
	        "Team review today.",
	        "Pass, need to finish prep."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Проверяю варианты стратегии.",
	        "На тренировке в Доте, позже."
	      ],
	      "en": [
	        "Exploring strategic options.",
	        "Dota practice now, later."
	      ]
	    }
	  }
	},
	{
	  "name": "ATF",
	  "role": "ENTRY",
	  "base": 54,
	  "seed_elo": 1650,
	  "age": 21,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.7,
	    "TRAIN": 0.96,
	    "TEAM": 0.72,
	    "AIM": 1.18,
	    "DM": 0.98,
	    "REST": 1.07,
	    "OTHER": 1.76
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    66,
	    59,
	    94
	  ],
	  "media_goal": [
	    "Освоить агрессивные выходы с надёжной поддержкой команды",
	    "Master aggressive executes backed by reliable trades"
	  ],
	  "legend_stats": {
	    "start": [
	      56,
	      62,
	      52,
	      60,
	      58,
	      62,
	      55,
	      48,
	      52,
	      62
	    ],
	    "caps": [
	      83,
	      90,
	      78,
	      87,
	      85,
	      87,
	      81,
	      73,
	      77,
	      88
	    ],
	    "maps": [
	      54,
	      55,
	      53,
	      46,
	      58
	    ],
	    "consistency": 55,
	    "potential": 85,
	    "style": "Активное занятие пространства под размен"
	  },
	  "ru": "Профессиональный дотер, известный игрой на третьей позиции. В CS его игровой образ предпочитает активное занятие пространства и тренировку первых контактов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Professional Dota player known for offlane play. His fictional CS profile favors active space-taking and practicing opening contacts. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть слот под энтри?",
	        "Го, проверим быстрый выход."
	      ],
	      "en": [
	        "Hey, got an entry slot?",
	        "Let's try a fast execute."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я займу пространство, держите размен.",
	        "Если быстрый выход не работает, меняем темп."
	      ],
	      "en": [
	        "I'll take space; be ready to trade.",
	        "If the rush fails, change tempo."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, успею до командной сессии.",
	        "Принимаю, если готовы сразу стартовать."
	      ],
	      "en": [
	        "Sure, time before team practice.",
	        "I'm in if we're starting right away."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня праки, позже сыграем.",
	        "Пас, сначала основная тренировка."
	      ],
	      "en": [
	        "Scrims today, let's play later.",
	        "Pass, main practice comes first."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на Дота-праке.",
	        "Разбираю матч, отвечу после."
	      ],
	      "en": [
	        "In Dota scrims now.",
	        "Reviewing a match, reply later."
	      ]
	    }
	  }
	},
	{
	  "name": "Stray228",
	  "role": "IGL",
	  "base": 45,
	  "seed_elo": 1200,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.7,
	    "TEAM": 0.91,
	    "AIM": 0.54,
	    "DM": 0.46,
	    "REST": 1.08,
	    "OTHER": 1.55
	  },
	  "media_traits": [
	    "WARM",
	    72,
	    90,
	    68
	  ],
	  "media_goal": [
	    "Собрать вечерний стак и провести серию без потери командной координации",
	    "Build an evening stack and complete a coordinated series"
	  ],
	  "legend_stats": {
	    "start": [
	      38,
	      42,
	      39,
	      40,
	      44,
	      55,
	      49,
	      45,
	      65,
	      43
	    ],
	    "caps": [
	      64,
	      68,
	      64,
	      65,
	      69,
	      79,
	      73,
	      71,
	      84,
	      68
	    ],
	    "maps": [
	      45,
	      46,
	      41,
	      38,
	      43
	    ],
	    "consistency": 52,
	    "potential": 71,
	    "style": "Темп команды и адаптация через общение"
	  },
	  "ru": "Стример Dota 2, известный трансляциями и обучающими игровыми форматами. В вымышленной CS-карьере развивает коммуникацию и управление темпом. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Dota 2 streamer known for broadcasts and educational gaming formats. His fictional CS career emphasizes communication and tempo control. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, народ, кто сегодня в стеке?",
	        "Привет, есть вечерняя катка?"
	      ],
	      "en": [
	        "Hey, who's stacking tonight?",
	        "Hey, got an evening game?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не спешите, давайте дождёмся информации.",
	        "Разменялись — теперь спокойно меняем темп."
	      ],
	      "en": [
	        "Wait for information before rushing.",
	        "We traded; now let's change the pace."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю, если все на связи.",
	        "Го, есть время до эфира."
	      ],
	      "en": [
	        "I'm in if everyone is on comms.",
	        "Sure, time before stream."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня Дота на стриме, перенесём.",
	        "Пас, нужно закончить эфир."
	      ],
	      "en": [
	        "Dota stream today, let's reschedule.",
	        "Pass, need to finish the broadcast."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас объясняю игру зрителям.",
	        "На трансляции, позже отвечу."
	      ],
	      "en": [
	        "Explaining the game to viewers now.",
	        "Live right now, reply later."
	      ]
	    }
	  }
	},
	{
	  "name": "rostislav_999",
	  "role": "ENTRY",
	  "base": 49,
	  "seed_elo": 1400,
	  "age": 24,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.91,
	    "TRAIN": 0.91,
	    "TEAM": 0.63,
	    "AIM": 1.06,
	    "DM": 0.92,
	    "REST": 1.02,
	    "OTHER": 1.48
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    59,
	    66,
	    90
	  ],
	  "media_goal": [
	    "Преодолеть собственный рекорд ELO без серий необдуманных повторных пиков",
	    "Beat a personal ELO record while avoiding repeated reckless peeks"
	  ],
	  "legend_stats": {
	    "start": [
	      54,
	      58,
	      47,
	      51,
	      50,
	      45,
	      44,
	      39,
	      48,
	      49
	    ],
	    "caps": [
	      79,
	      84,
	      73,
	      78,
	      78,
	      72,
	      72,
	      65,
	      75,
	      77
	    ],
	    "maps": [
	      52,
	      47,
	      44,
	      42,
	      49
	    ],
	    "consistency": 47,
	    "potential": 78,
	    "style": "Первый контакт и рейтинговая дисциплина"
	  },
	  "ru": "Русскоязычный Dota-стример, участвующий в медийных турнирах. В CS его игровой образ ориентирован на рост рейтинга, индивидуальную подготовку и развитие стабильности. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Russian-speaking Dota streamer who participates in creator tournaments. His fictional CS profile focuses on rating growth, individual preparation and consistency. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, сегодня хочу апнуть рейтинг.",
	        "Го, если готовы играть на результат."
	      ],
	      "en": [
	        "Hey, looking to gain rating today.",
	        "Let's go if we're playing to win."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала разогрев, потом быстрый контакт.",
	        "Не будем повторно пикать без размена."
	      ],
	      "en": [
	        "Warm up first, then take opening contact.",
	        "No repeated peeks without a trade."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, одну серию успею.",
	        "Кидай инвайт, готов."
	      ],
	      "en": [
	        "Sure, time for one series.",
	        "Send the invite, ready."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотный гринд в Доте.",
	        "Пас, лучше восстановиться."
	      ],
	      "en": [
	        "Busy grinding Dota today.",
	        "Pass, better to recover."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас играю рейтинговую в Доте.",
	        "На эфире, потом отвечу."
	      ],
	      "en": [
	        "In a ranked Dota game now.",
	        "On stream, reply later."
	      ]
	    }
	  }
	},
	{
	  "name": "LenaGol0vach",
	  "role": "RIFLER",
	  "base": 47,
	  "seed_elo": 1300,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.85,
	    "TRAIN": 0.83,
	    "TEAM": 0.7,
	    "AIM": 0.82,
	    "DM": 0.74,
	    "REST": 1.09,
	    "OTHER": 1.58
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    51,
	    77,
	    85
	  ],
	  "media_goal": [
	    "Научиться сохранять качество разменов после серии проигранных раундов",
	    "Keep trade quality consistent after a streak of lost rounds"
	  ],
	  "legend_stats": {
	    "start": [
	      49,
	      51,
	      48,
	      46,
	      48,
	      49,
	      46,
	      42,
	      55,
	      48
	    ],
	    "caps": [
	      75,
	      77,
	      74,
	      72,
	      74,
	      75,
	      73,
	      69,
	      79,
	      74
	    ],
	    "maps": [
	      48,
	      45,
	      43,
	      50,
	      41
	    ],
	    "consistency": 48,
	    "potential": 74,
	    "style": "Активные размены и восстановление после ошибок"
	  },
	  "ru": "Стример Dota 2, также участвовавший в Streamers League #1 по CS2. Его вымышленный игровой профиль делает упор на размены и стабильную реакцию на ошибки. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Dota 2 streamer who also participated in CS2 Streamers League #1. His fictional game profile emphasizes trading and recovering from mistakes. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, ну что, попробуем КС?",
	        "Здорово, кто сегодня играет?"
	      ],
	      "en": [
	        "Hey, ready to try CS?",
	        "Hey, who's playing today?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дайте флеш, я подержу размен.",
	        "Проиграли раунд — следующий играем аккуратнее."
	      ],
	      "en": [
	        "Flash me in, I'll cover the trade.",
	        "Lost that round; play the next one cleaner."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, пока есть окно между эфирами.",
	        "Принимаю, давай соберёмся."
	      ],
	      "en": [
	        "Sure, got a gap between streams.",
	        "I'm in, let's assemble."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня основной эфир по Доте.",
	        "Пас, на сегодня игр достаточно."
	      ],
	      "en": [
	        "Main Dota broadcast today.",
	        "Pass, enough games for today."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на рейтинговой сессии.",
	        "В эфире, личку проверю позже."
	      ],
	      "en": [
	        "In a ranked session now.",
	        "Live, I'll check messages later."
	      ]
	    }
	  }
	},
	{
	  "name": "zxcursed",
	  "role": "ENTRY",
	  "base": 55,
	  "seed_elo": 1700,
	  "age": 25,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.89,
	    "TRAIN": 0.84,
	    "TEAM": 0.52,
	    "AIM": 1.13,
	    "DM": 0.96,
	    "REST": 1.12,
	    "OTHER": 1.56
	  },
	  "media_traits": [
	    "RESERVED",
	    58,
	    42,
	    87
	  ],
	  "media_goal": [
	    "Довести индивидуальный первый контакт до стабильной игры на трёх картах",
	    "Make opening duels consistent across three maps"
	  ],
	  "legend_stats": {
	    "start": [
	      59,
	      63,
	      52,
	      58,
	      55,
	      49,
	      47,
	      40,
	      43,
	      56
	    ],
	    "caps": [
	      84,
	      88,
	      77,
	      85,
	      81,
	      75,
	      74,
	      66,
	      68,
	      83
	    ],
	    "maps": [
	      57,
	      51,
	      48,
	      43,
	      55
	    ],
	    "consistency": 49,
	    "potential": 80,
	    "style": "Резкий контакт и самостоятельный контроль темпа"
	  },
	  "ru": "Русскоязычный автор игрового контента по Dota 2. В вымышленном CS-профиле предпочитает короткие сосредоточенные сессии и индивидуальную механику; художественный портрет не является подтверждением внешности. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Russian-speaking Dota 2 content creator. His fictional CS profile favors focused sessions and individual mechanics; the stylized portrait is not a verified likeness. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть слот?",
	        "Привет, какая карта?"
	      ],
	      "en": [
	        "Yo, got a slot?",
	        "Hey, which map?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дам первый контакт, размен держи.",
	        "Не суетимся, дождусь тайминга."
	      ],
	      "en": [
	        "I'll take first contact, hold the trade.",
	        "Stay calm, I'll wait for the timing."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, одну карту сыграю.",
	        "Ок, стартуем."
	      ],
	      "en": [
	        "Sure, one map.",
	        "Okay, let's start."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой формат, пас.",
	        "Не сейчас, позже."
	      ],
	      "en": [
	        "Different stream today, pass.",
	        "Not now, later."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На эфире.",
	        "Занят, вернусь позже."
	      ],
	      "en": [
	        "Live right now.",
	        "Busy, back later."
	      ]
	    }
	  }
	},
	{
	  "name": "TpaBoMaH",
	  "role": "SUPPORT",
	  "base": 44,
	  "seed_elo": 1100,
	  "age": 32,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.66,
	    "TRAIN": 1.1,
	    "TEAM": 0.83,
	    "AIM": 0.53,
	    "DM": 0.43,
	    "REST": 1.1,
	    "OTHER": 1.65
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    84,
	    74,
	    78
	  ],
	  "media_goal": [
	    "Создать надёжные нестандартные раскидки для трёх игровых карт",
	    "Develop reliable unconventional utility sets for three maps"
	  ],
	  "legend_stats": {
	    "start": [
	      35,
	      40,
	      39,
	      40,
	      43,
	      59,
	      53,
	      60,
	      55,
	      44
	    ],
	    "caps": [
	      61,
	      67,
	      65,
	      66,
	      70,
	      83,
	      80,
	      87,
	      79,
	      70
	    ],
	    "maps": [
	      43,
	      49,
	      53,
	      42,
	      45
	    ],
	    "consistency": 57,
	    "potential": 73,
	    "style": "Нестандартные раскидки и контроль пространства"
	  },
	  "ru": "Dota-стример, известный игровыми экспериментами и контентом о Techies. В вымышленной CS-карьере исследует гранаты, отвлекающие манёвры и командные выходы. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Dota streamer known for gameplay experiments and Techies content. His fictional CS career explores utility, misdirection and team executes. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть идея для новой раскидки.",
	        "Здорово, проверим необычный выход?"
	      ],
	      "en": [
	        "Hey, got an idea for a utility set.",
	        "Hey, try an unusual execute?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подождите, дым ещё не раскрылся.",
	        "Давайте отвлечём их гранатами и сменим направление."
	      ],
	      "en": [
	        "Wait, the smoke hasn't bloomed yet.",
	        "Distract with utility and rotate."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, хочу проверить одну связку.",
	        "Принимаю, только сначала разомнёмся."
	      ],
	      "en": [
	        "Sure, want to try a setup.",
	        "I'm in, warm up first."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня готовлю формат по Доте.",
	        "Пас, надо закончить тренировку."
	      ],
	      "en": [
	        "Preparing a Dota stream today.",
	        "Pass, need to finish practice."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас разбираю новую стратегию.",
	        "В эфире, потом в личку."
	      ],
	      "en": [
	        "Reviewing a new strategy now.",
	        "Live, message later."
	      ]
	    }
	  }
	},
	{
	  "name": "ybicanoooobov",
	  "role": "RIFLER",
	  "base": 52,
	  "seed_elo": 1500,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.95,
	    "TRAIN": 0.81,
	    "TEAM": 0.82,
	    "AIM": 0.85,
	    "DM": 0.81,
	    "REST": 1.04,
	    "OTHER": 1.49
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    66,
	    80,
	    84
	  ],
	  "media_goal": [
	    "Выработать устойчивую форму в длинных рейтинговых сериях",
	    "Build consistent form across long ranked sessions"
	  ],
	  "legend_stats": {
	    "start": [
	      55,
	      56,
	      54,
	      49,
	      54,
	      53,
	      50,
	      46,
	      57,
	      51
	    ],
	    "caps": [
	      80,
	      81,
	      80,
	      75,
	      80,
	      79,
	      76,
	      73,
	      81,
	      78
	    ],
	    "maps": [
	      50,
	      54,
	      45,
	      47,
	      52
	    ],
	    "consistency": 56,
	    "potential": 78,
	    "style": "Длинные сессии и устойчивые размены"
	  },
	  "ru": "Автор игровых трансляций и участник медийных событий Dota 2. В вымышленной CS-карьере предпочитает рейтинговые серии и надёжную работу в паре. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Gaming broadcaster and participant in Dota 2 creator events. His fictional CS career favors ranked series and reliable pair play. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, кто на длинную серию?",
	        "Привет, есть место в стаке?"
	      ],
	      "en": [
	        "Hey, who's up for a long series?",
	        "Hey, any room in the stack?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Работаем парами, не отдаём размены.",
	        "Держим темп, не форсим после проигрыша."
	      ],
	      "en": [
	        "Work in pairs, don't give up trades.",
	        "Keep tempo; don't force after a loss."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, несколько карт успею.",
	        "Принимаю, давай сразу в лобби."
	      ],
	      "en": [
	        "Sure, time for a few maps.",
	        "I'm in, let's lobby now."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня длинный эфир по Доте.",
	        "Пас, уже отыграл достаточно."
	      ],
	      "en": [
	        "Long Dota stream today.",
	        "Pass, played enough already."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На рейтинговом стриме, позже.",
	        "Сейчас тестирую новый патч."
	      ],
	      "en": [
	        "Ranked stream now, later.",
	        "Trying the new patch."
	      ]
	    }
	  }
	},
	{
	  "name": "cheatbanned",
	  "role": "SUPPORT",
	  "base": 50,
	  "seed_elo": 1450,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.79,
	    "TRAIN": 0.85,
	    "TEAM": 0.8,
	    "AIM": 0.68,
	    "DM": 0.6,
	    "REST": 1.13,
	    "OTHER": 1.51
	  },
	  "media_traits": [
	    "CALM",
	    80,
	    76,
	    74
	  ],
	  "media_goal": [
	    "Закрепить надёжную игру на поддержке без зависимости от удачных серий",
	    "Build reliable support play without relying on winning streaks"
	  ],
	  "legend_stats": {
	    "start": [
	      47,
	      49,
	      48,
	      45,
	      49,
	      55,
	      54,
	      56,
	      59,
	      47
	    ],
	    "caps": [
	      73,
	      75,
	      74,
	      71,
	      75,
	      79,
	      80,
	      83,
	      82,
	      73
	    ],
	    "maps": [
	      47,
	      51,
	      48,
	      45,
	      49
	    ],
	    "consistency": 64,
	    "potential": 75,
	    "style": "Безопасная поддержка и повторяемые упражнения"
	  },
	  "ru": "Ветеран русскоязычных трансляций Dota 2. Его вымышленный CS-профиль строится вокруг стабильности, поддержки и постепенной тренировки. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Veteran Russian-speaking Dota 2 broadcaster. His fictional CS profile prioritizes consistency, support and gradual practice. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, спокойно сыграем?",
	        "Здорово, нужен саппорт?"
	      ],
	      "en": [
	        "Hey, up for a relaxed game?",
	        "Hey, need a support?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я подержу тыл, дайте знать когда выход.",
	        "Не меняем план без новой информации."
	      ],
	      "en": [
	        "I'll cover the flank, call the execute.",
	        "Don't change the plan without new information."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, есть время на пару карт.",
	        "Го, я возьму гранаты."
	      ],
	      "en": [
	        "Sure, time for a couple maps.",
	        "Let's go, I'll bring utility."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня эфир уже запланирован.",
	        "Пас, сделаю перерыв."
	      ],
	      "en": [
	        "Stream already scheduled today.",
	        "Pass, taking a break."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Общаюсь с чатом, позже отвечу.",
	        "На трансляции, сейчас не смогу."
	      ],
	      "en": [
	        "Talking to chat, reply later.",
	        "Live right now, can't."
	      ]
	    }
	  }
	},
	{
	  "name": "Dread",
	  "role": "IGL",
	  "base": 54,
	  "seed_elo": 1550,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.81,
	    "TRAIN": 0.86,
	    "TEAM": 0.99,
	    "AIM": 0.64,
	    "DM": 0.55,
	    "REST": 1.16,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "LOYAL",
	    87,
	    82,
	    75
	  ],
	  "media_goal": [
	    "Собрать постоянный стак с понятными коллами и стабильными ролями",
	    "Build a permanent stack with clear calls and stable roles"
	  ],
	  "legend_stats": {
	    "start": [
	      44,
	      48,
	      47,
	      46,
	      49,
	      65,
	      61,
	      57,
	      67,
	      52
	    ],
	    "caps": [
	      69,
	      73,
	      72,
	      71,
	      75,
	      88,
	      86,
	      83,
	      90,
	      78
	    ],
	    "maps": [
	      50,
	      54,
	      49,
	      56,
	      47
	    ],
	    "consistency": 67,
	    "potential": 79,
	    "style": "Капитанская дисциплина и восстановление команды"
	  },
	  "ru": "Бывший профессиональный игрок DotA и Dota 2, известный также трансляциями и комментированием. В игровой CS-карьере использует опыт командной коммуникации. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Former professional DotA and Dota 2 player, also known for broadcasting and casting. His fictional CS career draws on team communication. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть нормальный стак?",
	        "Здорово, кто сегодня капитанит?"
	      ],
	      "en": [
	        "Hey, got a solid stack?",
	        "Hey, who's calling today?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала договоримся о ролях.",
	        "Не ругаемся, собираем следующий раунд."
	      ],
	      "en": [
	        "Agree on roles first.",
	        "No arguing; organize the next round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все готовы играть вместе.",
	        "Принимаю, давай по нормальному плану."
	      ],
	      "en": [
	        "Sure, if everyone's ready to play together.",
	        "I'm in, let's follow a real plan."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят трансляцией.",
	        "Пас, у команды тоже должен быть отдых."
	      ],
	      "en": [
	        "Busy broadcasting today.",
	        "Pass, the team needs rest too."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На разборе игр, позже.",
	        "Сейчас на эфире."
	      ],
	      "en": [
	        "Reviewing games, later.",
	        "On stream now."
	      ]
	    }
	  }
	},
	{
	  "name": "Cake",
	  "role": "RIFLER",
	  "base": 48,
	  "seed_elo": 1350,
	  "age": 36,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.73,
	    "TRAIN": 0.92,
	    "TEAM": 0.86,
	    "AIM": 0.64,
	    "DM": 0.57,
	    "REST": 1.1,
	    "OTHER": 1.62
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    81,
	    79,
	    77
	  ],
	  "media_goal": [
	    "Подготовить медийную пятёрку к первому полноценному CS-турниру",
	    "Prepare a creator stack for its first full CS tournament"
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      48,
	      46,
	      45,
	      47,
	      57,
	      54,
	      52,
	      59,
	      47
	    ],
	    "caps": [
	      73,
	      75,
	      73,
	      71,
	      74,
	      82,
	      81,
	      79,
	      83,
	      75
	    ],
	    "maps": [
	      46,
	      50,
	      53,
	      45,
	      48
	    ],
	    "consistency": 58,
	    "potential": 75,
	    "style": "Разбор ошибок и стабильные командные размены"
	  },
	  "ru": "Многопрофильный стример, известный как C_a_k_e, участник медийных событий Dota 2. В вымышленном CS-профиле совмещает практику с анализом командных решений. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Variety streamer known as C_a_k_e and participant in Dota 2 creator events. His fictional CS profile combines practice with analysis of team decisions. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть время на пару карт?",
	        "Здорово, давай сыграем медийным стаком."
	      ],
	      "en": [
	        "Hey, time for a couple maps?",
	        "Hey, let's play a creator stack."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "После раунда обсудим, что не сработало.",
	        "Сыграем от размена, не разделяемся."
	      ],
	      "en": [
	        "After the round, discuss what failed.",
	        "Play for trades, don't split."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, успеваю до следующего формата.",
	        "Принимаю, проверим сыгранность."
	      ],
	      "en": [
	        "Sure, time before the next segment.",
	        "I'm in, let's check coordination."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой игровой формат.",
	        "Пас, отложим до свободного дня."
	      ],
	      "en": [
	        "Different game format today.",
	        "Pass, another day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Разбираю предыдущий матч.",
	        "Сейчас стрим, потом отвечу."
	      ],
	      "en": [
	        "Reviewing the previous match.",
	        "Streaming now, reply later."
	      ]
	    }
	  }
	},
	{
	  "name": "VooDooSh",
	  "role": "IGL",
	  "base": 45,
	  "seed_elo": 1200,
	  "age": 38,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.64,
	    "TRAIN": 0.97,
	    "TEAM": 0.85,
	    "AIM": 0.5,
	    "DM": 0.44,
	    "REST": 1.2,
	    "OTHER": 1.62
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    89,
	    84,
	    72
	  ],
	  "media_goal": [
	    "Разработать несколько экономически устойчивых тактик для любительского кубка",
	    "Develop several resource-efficient tactics for an amateur cup"
	  ],
	  "legend_stats": {
	    "start": [
	      36,
	      39,
	      39,
	      38,
	      43,
	      62,
	      56,
	      55,
	      62,
	      45
	    ],
	    "caps": [
	      61,
	      65,
	      65,
	      63,
	      69,
	      86,
	      82,
	      81,
	      86,
	      70
	    ],
	    "maps": [
	      42,
	      48,
	      53,
	      48,
	      44
	    ],
	    "consistency": 62,
	    "potential": 73,
	    "style": "Стратегическая подготовка и распределение ресурсов"
	  },
	  "ru": "Стример стратегических и других игр, участвующий в мероприятиях сообщества Dota 2. В вымышленной CS-карьере уделяет внимание экономике, планированию и командной организации. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Strategy and variety streamer participating in Dota 2 community events. His fictional CS career focuses on economy, planning and team organization. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, какой план на серию?",
	        "Здорово, кто отвечает за экономику?"
	      ],
	      "en": [
	        "Hey, what's the plan for the series?",
	        "Hey, who's managing economy?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала посчитаем закуп, потом рискнём.",
	        "Нам важнее сохранить ресурсы, чем лишний фраг."
	      ],
	      "en": [
	        "Calculate the buy before taking a risk.",
	        "Resources matter more than an extra frag."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, сыграем пару продуманных карт.",
	        "Принимаю, есть время до эфира."
	      ],
	      "en": [
	        "Sure, a couple of planned maps.",
	        "I'm in, time before stream."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня стратегический стрим.",
	        "Пас, перенесём на другой день."
	      ],
	      "en": [
	        "Strategy stream today.",
	        "Pass, let's reschedule."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас готовлю следующий формат.",
	        "На трансляции, напишу позже."
	      ],
	      "en": [
	        "Preparing the next segment.",
	        "Live, I'll message later."
	      ]
	    }
	  }
	},
	# Played CS2 creator tournaments; no inferred FACEIT account, Elo, or pro contract.
	{"name":"Leron_Baron","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/winlinestarseries/4787","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"ru":"Leron_Baron сыграла за Cutierover Club в WINLINE Star Series CS S4 и за Team ct0m в Streamers Battle CS #6. Здесь показан игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Leron_Baron played for Cutierover Club at WINLINE Star Series CS Season 4 and Team ct0m at Streamers Battle CS #6. This is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"IRBITka","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/winlinestarseries/4787","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"ru":"IRBITka сыграла за Cutierover Club в WINLINE Star Series CS S4 и за Team hooch в Streamers Battle CS #6. Здесь показан игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"IRBITka played for Cutierover Club at WINLINE Star Series CS Season 4 and Team hooch at Streamers Battle CS #6. This is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"VladRagovsky","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/betboomstreamersbattle/10067","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"ru":"VladRagovsky сыграл за свою команду в Streamers Battle CS #6. Его состав встретился с Team hooch на групповом этапе. Здесь показан игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"VladRagovsky played for his own team at Streamers Battle CS #6, including a group-stage match against Team hooch. This is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Cutierover","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/winlinestarseries/4787","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"ru":"Cutierover возглавила свой состав в WINLINE Star Series CS S4 и сыграла против Recrent Club. На соревновательной сцене известна и как Katherine. Здесь показан игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Cutierover led her squad at WINLINE Star Series CS Season 4 and played against Recrent Club. She has competed under the alias Katherine. This is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"yuuechka","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/winlinestarseries/4795","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"ru":"yuuechka сыграла за Buster Club в WINLINE Star Series CS S4 и за команду Серёги Пирата в Streamers Battle CS #6. Здесь показан игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"yuuechka played for Buster Club at WINLINE Star Series CS Season 4 and Team Serega Pirat at Streamers Battle CS #6. This is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Morana Battory","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/475","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"ru":"Morana Battory сыграла за Bratishkin Club в WINLINE Star Series CS S4, в том числе в победном финале против leva2k Club. Здесь показан игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Morana Battory played for Bratishkin Club at WINLINE Star Series CS Season 4, including the grand-final win against leva2k Club. This is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"MegaRush","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/403","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"ru":"MegaRush ведёт канал о CS2 и сыграл за Buster Club в WINLINE Star Series CS S4, в том числе против korya_mc Club. Здесь показан игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"MegaRush creates CS2 content and played for Buster Club at WINLINE Star Series CS Season 4, including a match against korya_mc Club. This is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Akyuliych","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/matches/2388892/team-cs2news-vs-team-buster-betboom-streamers-battle-season-4-finals","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Akyuliych сыграла за Team Buster на LAN-финалах BetBoom Streamers Battle CS 4, включая серию против Team CS2NEWS. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Akyuliych played for Team Buster at the BetBoom Streamers Battle CS 4 LAN Finals, including the series against Team CS2NEWS. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Korya_MC","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/434","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Korya_MC возглавила свой состав в WINLINE Star Series CS S4 и сыграла против NS Club на групповом этапе. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Korya_MC led her team at WINLINE Star Series CS Season 4 and played against NS Club in the group stage. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Murzofix","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/434","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Murzofix сыграл за korya_mc Club в WINLINE Star Series CS S4, в том числе в групповом матче против NS Club. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Murzofix played for korya_mc Club at WINLINE Star Series CS Season 4, including a group-stage match against NS Club. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"m4ga","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/434","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"m4ga сыграл за korya_mc Club в WINLINE Star Series CS S4 и за Team shoke на BetBoom Streamers Battle CS 5. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"m4ga played for korya_mc Club at WINLINE Star Series CS Season 4 and for Team shoke at BetBoom Streamers Battle CS 5. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Bandurka","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/matches/2395647/team-recrent-vs-team-shoke-betboom-streamers-battle-season-5","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример Bandurka, выступавший как Dimaoneshot, сыграл за Team Recrent против Team shoke на BetBoom Streamers Battle CS 5. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer Bandurka, also known as Dimaoneshot, played for Team Recrent against Team shoke at BetBoom Streamers Battle CS 5. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"avice","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/s/betboomstreamersbattle?after=9820","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример avice сыграл за Team SCADE на BetBoom Streamers Battle CS 6 вместе с shadowkek, chopper, deko и Evelone. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer avice played for Team SCADE at BetBoom Streamers Battle CS 6 with shadowkek, chopper, deko and Evelone. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"8urd1DON","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/s/betboomstreamersbattle?before=7109","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Хоккеист Антон Бурдасов сыграл под ником 8urd1DON за Team zoneR на BetBoom Streamers Battle CS 5. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Hockey player Anton Burdasov played under the alias 8urd1DON for Team zoneR at BetBoom Streamers Battle CS 5. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Chr1swave","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://www.hltv.org/matches/2388893/team-cyberdynamo-vs-team-cs2news-betboom-streamers-battle-season-4-finals","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Chr1swave сыграла за Team CyberDynamo в победном LAN-финале BetBoom Streamers Battle CS 4 против Team CS2NEWS. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Chr1swave played for Team CyberDynamo in its BetBoom Streamers Battle CS 4 LAN final win over Team CS2NEWS. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"relaxcis","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/428","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример relaxcis сыграл за Jerry Club против cutierover Club в WINLINE Star Series CS S4; ранее сыграл в финале BetBoom Streamers Battle CS 4. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer relaxcis played for Jerry Club against cutierover Club at WINLINE Star Series CS Season 4 and previously played in the BetBoom Streamers Battle CS 4 final. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"CAWABAW","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/s/betboomstreamersbattle?after=9820","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Комик Александр Ваш сыграл под ником CAWABAW за Team OverDrive в BetBoom Streamers Battle CS 6. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Comedian Alexander Vash played as CAWABAW for Team OverDrive at BetBoom Streamers Battle CS 6. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"almazer","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/s/betboomstreamersbattle?before=7109","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Бывший игрок forZe Алмаз Асадуллин сыграл под ником almazer за Team zoneR на BetBoom Streamers Battle CS 5. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Former forZe player Almaz Asadullin played as almazer for Team zoneR at BetBoom Streamers Battle CS 5. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Ubica","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/419","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример Ubica сыграл за Recrent Club против PCH3LK1N Club в WINLINE Star Series CS S4. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer Ubica played for Recrent Club against PCH3LK1N Club at WINLINE Star Series CS Season 4. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"M1xerboy","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/475","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример M1xerboy сыграл за leva2k Club в финале WINLINE Star Series CS S4 против Bratishkin Club. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer M1xerboy played for leva2k Club against Bratishkin Club in the WINLINE Star Series CS Season 4 final. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Acool","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/429","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример Acool (acoolbek) сыграл за WorldEdit Club против leva2k Club на WINLINE Star Series CS S4. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer Acool (acoolbek) played for WorldEdit Club against leva2k Club at WINLINE Star Series CS Season 4. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"Davay Po Novoy","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://cs2starseries.ru/match/419","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример Davay Po Novoy сыграл за PCH3LK1N Club против Recrent Club на WINLINE Star Series CS S4. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer Davay Po Novoy played for PCH3LK1N Club against Recrent Club at WINLINE Star Series CS Season 4. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."},
	{"name":"uuraniummm","role":"RIFLER","base":34,"seed_elo":0,"category":"STREAMER","talent":"ORDINARY","rank":0,"role_known":false,"source":"https://t.me/s/betboomstreamersbattle?before=5920","reference_status":"PUBLIC_PARTICIPATION","cs2_media_guest_v1":true,"cs2_media_live_debut_v1":true,"ru":"Стример uuraniummm (uraniumrr) сыграла за Shadowkek Team против КиберДинамо на BetBoom Streamers Battle × Динамо CS 4. В ESPORTS CAREER SIMULATOR это игровой образ, не реальные рейтинг, результаты или клубный контракт.","en":"Streamer uuraniummm (uraniumrr) played for Shadowkek Team against CyberDynamo at BetBoom Streamers Battle × Dynamo CS 4. In ESPORTS CAREER SIMULATOR this is an in-game character, not a reconstruction of actual ratings, results, or a pro contract."}
]
# Append new profiles at the end: existing numeric IDs are permanent save keys.
const COUNT: int = 465

static func lookup(id: String) -> Dictionary:
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int():
		return {}
	var n := int(id.trim_prefix("npc_"))-FIRST_ID
	return DATA[n] if n>=0 and n<COUNT and not bool(DATA[n].get("removed",false)) else {}

static func biography(id: String, ru: bool) -> Dictionary:
	var p := lookup(id)
	if p.is_empty():
		return {}
	var kind := "FICTION" if p["category"]=="FACEIT" or (p["category"]=="ATHLETE" and int(p.get("source_elo",0))==0) or Special.is_identity(id) or bool(p.get("media_pack_v1",false)) else "REFERENCE"
	var result := {"kind":kind,"text":p["ru" if ru else "en"]}
	if kind=="REFERENCE":
		result["source"]=p["source"]
	return result
