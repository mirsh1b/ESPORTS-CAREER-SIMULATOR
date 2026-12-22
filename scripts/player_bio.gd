extends RefCounted

const Lore = preload("res://scripts/player_lore_catalog.gd")
const Expansion = preload("res://scripts/roster_expansion.gd")
const VERIFIED = preload("res://scripts/biographies/verified.gd").VERIFIED
const CUSTOM_FICTION = {
  "npc_0000": {
    "ru": "s0n1c начинал с вечерних миксов и долгих разборов демо. В игре он ищет постоянный состав, где сможет раскрыть свой потенциал, а не просто гоняться за Elo. На тренировках пробует новые позиции, чтобы лучше понимать партнёров.",
    "en": "s0n1c started in evening mixes and spent hours reviewing demos. In the game he hopes to find a steady roster where he can develop instead of just chasing Elo. In practice he tries unfamiliar positions to understand his teammates better."
  },
  "npc_0001": {
    "ru": "skyito привык учиться на ошибках сильных соперников. Мечтает однажды пройти открытые квалификации вместе с друзьями, с которыми начинал играть. Особенно ценит партнёров, которые спокойно обсуждают проигранные раунды.",
    "en": "skyito learns from mistakes against strong opponents. He hopes to qualify for an open tournament with the friends he started playing with. He particularly values teammates who calmly discuss lost rounds."
  },
  "npc_0002": {
    "ru": "kiwi2004 начинал на домашнем компьютере и постепенно освоил командную игру в любительских лигах. Собирает собственную библиотеку раскидок и хочет попасть на первый LAN. Старается оценивать прогресс по качеству решений, а не только по счёту.",
    "en": "kiwi2004 started on a home computer and learned teamwork in amateur leagues. He collects utility lineups and hopes to reach his first LAN. He tries to judge progress by decisions rather than the scoreboard alone."
  },
  "npc_0003": {
    "ru": "apex_snow пришёл в соревновательный CS через небольшие онлайн-турниры. Его цель — стать надёжным тиммейтом, которому доверяют в решающих раундах. Пока ищет баланс между риском в дуэлях и терпеливой игрой.",
    "en": "apex_snow entered competitive CS through small online tournaments. His goal is to become a reliable teammate trusted in decisive rounds. He is still finding a balance between taking duels and playing patiently."
  }
}

static func describe(p: Dictionary, language: String = "ru") -> Dictionary:
	var ru := language == "ru"
	var id := str(p.get("id",""))
	if id == "you":
		return {"kind":"PLAYER","text":"Твоя история формируется по ходу карьеры." if ru else "Your story develops as your career progresses."}
	if bool(p.get("is_alias",false)) or id.begins_with("npc_alt_"):
		return {"kind":"PRIVATE","text":"Биография этого аккаунта не раскрыта." if ru else "This account has no public biography."}
	var expansion := Expansion.biography(id,ru)
	if not expansion.is_empty():
		return expansion
	if VERIFIED.has(id):
		var entry: Dictionary = VERIFIED[id]
		return {"kind":"VERIFIED","text":entry["ru" if ru else "en"],"source":entry["source"]}
	var reference := Lore.describe_reference(id,ru)
	if not reference.is_empty():
		return reference
	if CUSTOM_FICTION.has(id):
		return {"kind":"FICTION","text":CUSTOM_FICTION[id]["ru" if ru else "en"]}
	return {"kind":"FICTION","text":Lore.fictional(id,ru)}
