extends SceneTree
# Static labels and stable IDs only, no world clock, lobby or lineup simulation.
const Display=preload("res://scripts/hltv_teams/role_labels.gd")

func _initialize()->void:
	var c:={"preferred_role":"AWP","faceit_players":[
		{"id":"npc_0025","preferred_role":"SUPPORT","name":"KSCERATO"},
		{"id":"npc_0999","name":"yuurih"},
		{"id":"npc_0044","generation_v2":{},"preferred_role":"IGL"},
		{"id":"npc_0055","development":{"role_aptitude_v1":{}}},
		{"id":"npc_0018","retired_day":2}]}
	var original:=c.duplicate(true)
	var slot:={"role":"SUPPORT"}
	var a:=Display.describe(c,"npc_0025",slot,true)
	var b:=Display.describe(c,"npc_0999",{"role":"RIFLER"},true)
	assert(a.main=="RIFLER" and a.slot=="SUPPORT" and a.heading=="Рифлер")
	assert(a.assignment=="В пятёрке: Саппорт" and b.heading=="Рифлер" and b.assignment.is_empty())
	assert(Display.describe(c,"npc_0025",slot).assignment=="В клубе: Саппорт")
	print("HLTV primary and starter roles OK")
	assert(Display.primary(c,"npc_0044")=="IGL")
	for id in ["npc_0055","npc_0018","npc_alt_0025_1","unknown",""]:
		assert(Display.primary(c,id)=="—")
	assert(Display.describe(c,"unknown",{},true).heading=="Роль не указана")
	assert(Display.describe(c,"unknown",slot,true).heading=="В пятёрке: Саппорт")
	assert(Display.describe(c,"you",slot).slot=="—")
	assert(Display.describe(c,"you",slot,true).main=="AWP")
	assert(c==original and slot=={"role":"SUPPORT"})
	print("HLTV unknown, generated, human and immutable labels OK")
	quit()
