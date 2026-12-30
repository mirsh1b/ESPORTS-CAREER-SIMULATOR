extends RefCounted

const Birth = preload("res://scripts/career_creation_birth.gd")
const FACES := ["npc_0030","npc_900002","npc_0031","npc_0043"]
const SET := [
	["rifle_quad","Донкнул","За раунд убей 4 из винтовки, из них 3 в голову."],
	["ten_entries","Пустите меня первым","Сделай первое убийство раунда 10 раз за карту."],
	["monster","Что он творит?!","Сделай 35 убийств за карту с рейтингом 2,00 или выше."],
	["dragon","Дух дракона","Рифлером возьми MVP в 3 победах FACEIT подряд."],
	["lazy","Мне лень","Стань MVP на FACEIT без первых убийств раунда."],
	["one_game","Я на одну","Выиграй единственный матч FACEIT за день с 30+ убийствами."],
	["chill","На чиле","Выиграй карту с 20+ убийствами и максимум 5 смертями."],
	["talent","Талант пропадает","Набери 3 500 Elo на FACEIT до первого профконтракта."],
	["kid","Малыш на снайперке","Сделай 20 убийств с AWP за одну карту."],
	["magic","Как он это сделал?!","Выиграй клатч 1 в 3, убив всех троих с AWP."],
	["academy","Академия дала плоды","Набери 3 000 Elo на FACEIT за первые 90 дней карьеры."],
	["lightning","Жёлтая молния","Сделай по 3 убийства с AWP в двух раундах подряд на одной карте."],
	["simple","Это просто","Выиграй клатч 1 в 5."],
	["solo","Один против мира","Проиграй матч FACEIT с 35+ убийствами и званием MVP."],
	["king","Король без короны","Войди в топ-20 мира по итогам года до первой победы на Major."],
	["carry","Почему я должен всё делать сам?","Убей больше, чем все союзники вместе."],
]
const BONUS := "classic_cs"

static func award(first: Dictionary,key: String,stamp: Dictionary) -> void:
	if not first.has(key): first[key]=stamp.duplicate()

# A pending result is visible after midnight even if the player never queues again.
static func daily(book: Dictionary,day: int) -> Dictionary:
	var pending: Dictionary=book.get("only_match",{})
	return pending if int(pending.get("day",day))<day else {}

static func settle(c: Dictionary,book: Dictionary,result: Dictionary,me: int,stamp: Dictionary,entries: int,awp: int) -> void:
	var first: Dictionary=book.first
	var board: Array=result.scoreboard
	var player: Dictionary=board[me]
	var kills:=int(player.get("kills",-1))
	var score:=int(result.get("our_score",0))-int(result.get("enemy_score",0))
	var won:=score>0 if int(player.team)==0 else score<0
	if stamp.source=="FACEIT": won=bool(result.get("won",won))
	var mates:=0
	var total:=0
	for i in board.size():
		if i!=me and board[i].get("team")==player.team and board[i].has("kills"):
			mates+=1
			total+=int(board[i].kills)
	if mates==4 and kills>total: award(first,"carry",stamp)
	if kills>=35 and float(player.get("rating",0))>=2.0: award(first,"monster",stamp)
	if won and kills>=20 and int(player.get("deaths",99))<=5: award(first,"chill",stamp)
	if entries>=10: award(first,"ten_entries",stamp)
	if awp>=20: award(first,"kid",stamp)
	if stamp.source!="FACEIT": return
	var day:=int(stamp.day)
	var mvp:=int(result.get("mvp_index",-1))==me
	if mvp and entries==0 and kills>0: award(first,"lazy",stamp)
	if mvp and kills>=35 and not won: award(first,"solo",stamp)
	var streak: bool=won and mvp and player.get("role","")=="RIFLER"
	book["dragon_streak"]=mini(3,int(book.get("dragon_streak",0))+1) if streak else 0
	if book.dragon_streak==3: award(first,"dragon",stamp)
	var previous:=daily(book,day)
	if not previous.is_empty(): award(first,"one_game",previous)
	book.erase("only_match")
	if int(book.get("last_day",-1))!=day and won and kills>=30:
		book["only_match"]=stamp.duplicate()
	book["last_day"]=day
	var elo:=int(c.get("elo",0))
	var start:=int(c.get("development",{}).get("player_start_day",Birth.player_start_day(c)))
	if elo>=3000 and day>=start and day-start<90: award(first,"academy",stamp)
	var pro: Dictionary=c.get("pro_career",{})
	if elo>=3500 and not c.career_museum.get("unlocked",{}).has("FIRST_CONTRACT") and int(pro.get("highest_tier",-1))<0 and not pro.get("contract",{}):
		award(first,"talent",stamp)

static func receipts(c: Dictionary,book: Dictionary,unlocked: Dictionary) -> Dictionary:
	var first: Dictionary=book.get("first",{}).duplicate()
	var pending:=daily(book,int(c.get("day",1)))
	if not pending.is_empty(): award(first,"one_game",pending)
	if unlocked.has("WORLD_TOP20"):
		var rank:=int(unlocked.WORLD_TOP20.get("day",0))
		if not unlocked.has("MAJOR") or (rank>0 and rank<int(unlocked.MAJOR.get("day",0))):
			award(first,"king",unlocked.WORLD_TOP20)
	return first
