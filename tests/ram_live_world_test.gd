extends SceneTree
# Fixed profiles and settlements. No clock advance or world generation.
const Save=preload("res://scripts/save_manager.gd")
const Schema=preload("res://scripts/save_schema.gd")
const Growth=preload("res://scripts/player_attributes.gd")
const Pages=preload("res://scripts/npc_history_pages.gd")
const Parties=preload("res://scripts/npc_parties.gd")
const Contacts=preload("res://scripts/faceit_npc_contacts.gd")
const Chemistry=preload("res://scripts/team_chemistry.gd")

func _initialize() -> void:
	_run.call_deferred()

func _links() -> void:
	var save:=Save.new()
	root.add_child(save)
	var a:={"id":"npc_a","career_life":{"social_bonds":{}}}
	var b:={"id":"npc_b","career_life":{"social_bonds":{}}}
	Parties.interact(a,b,1,1,true,true)
	var link: Dictionary=a.career_life.social_bonds.npc_b
	assert(link.is_read_only() and is_same(link,b.career_life.social_bonds.npc_a))
	var c:={"player_name":"Тест","elo":850,"faceit_players":[a,b],"team_chemistry":{},"team_chemistry_balance_version":2}
	Chemistry._store(c.team_chemistry,a.id,b.id,[3,1,1,0,9,1,49.5],1)
	var row:={"status":"CONTACT","last_day":1,"wins":1,"games":1,"cooldown":0,"trust":44,"tension":0}
	var au:=Contacts.uid(a)
	var bu:=Contacts.uid(b)
	Contacts._store(Contacts.ensure(c),au,bu,row,1)
	row.trust=99
	assert(Contacts.row(c,a,b,1).trust==44)
	var raw: Dictionary=JSON.parse_string(JSON.stringify(c,"",true,true))
	var expected:=Schema.normalize(raw.duplicate(true),true,true)
	c=save._normalize_owned_for_restore(Schema,raw,true)
	assert(c==expected and var_to_bytes(c)==var_to_bytes(expected))
	a=c.faceit_players[0]
	b=c.faceit_players[1]
	link=a.career_life.social_bonds.npc_b
	assert(is_same(link,b.career_life.social_bonds.npc_a) and link.is_read_only())
	assert(is_same(c.team_chemistry.npc_a.npc_b,c.team_chemistry.npc_b.npc_a))
	assert(is_same(c[Contacts.FIELD][au][bu],c[Contacts.FIELD][bu][au]))
	var extended:={"extra":[{"k":0}]}
	extended.make_read_only()
	a.career_life.social_bonds["retired"]=extended
	c[Contacts.FIELD][au]["retired"]=extended
	var strange:=[1,2,3,4,5,6,{"score":7}]
	strange.make_read_only()
	c.team_chemistry.npc_a["legacy"]=strange
	var snap:=save._autosave_snapshot(c,Save.HistorySnapshot.Roster.new())
	assert(snap==c and is_same(link,snap.faceit_players[0].career_life.social_bonds.npc_b))
	assert(is_same(snap.team_chemistry.npc_a.npc_b,c.team_chemistry.npc_a.npc_b))
	assert(is_same(snap[Contacts.FIELD][au][bu],c[Contacts.FIELD][au][bu]))
	var held:=var_to_bytes(snap)
	Parties.interact(a,b,2,-1,true,false)
	Contacts._store(c[Contacts.FIELD],au,bu,row,2)
	Chemistry._store(c.team_chemistry,a.id,b.id,[4,1,2,0,11,2,48.5],2)
	extended.extra[0].k=1
	strange[6].score=9
	assert(Parties.bond(a,b).games==2 and Parties.bond(b,a).games==2)
	assert(Contacts.archive_sale(c,au)[bu].trust==99)
	assert(held==var_to_bytes(snap))
	Schema.normalize_npc_contacts({a.id:a,b.id:b})
	assert(not a.career_life.social_bonds.npc_b.is_read_only())
	save.free()
	print("PASS live social, ranked and chemistry links, extensions and pending save")

# The existing numeric columns turn day and counter ints into exact doubles.
# Compare every scalar directly, including sub-JSON precision, with no epsilon.
func _same_values(a: Variant,b: Variant) -> bool:
	if a is Dictionary:
		if not b is Dictionary or a.size()!=b.size(): return false
		for k in a:
			if not b.has(k) or not _same_values(a[k],b[k]): return false
		return true
	if a is Array:
		if not b is Array or a.size()!=b.size(): return false
		for i in a.size():
			if not _same_values(a[i],b[i]): return false
		return true
	return a==b

func _diaries() -> void:
	var p:={"id":"npc_live","skill":44.0}
	var growth:=Growth.ensure(p,p.id)
	p["condition"]={"history":[],"history_schema_version":1}
	var original: Array=[]
	var events: Array=[]
	var held: Dictionary={}
	var proof:=PackedByteArray()
	for date in range(1,151):
		if date%11==0: continue
		growth.attributes.aim+=0.000123456789
		if date%3==0: growth.maps.NUKE+=0.01
		Growth.record_history(p,date)
		original.append(growth.history_v1.back())
		for action in ["SLEEP","MATCH","TRAIN"]:
			var event:={"day":date,"action":action,"form":snappedf(0.1*date,0.1),"fatigue":0.0,"strain":0.1,"confidence":50.0}
			p.condition.history.append(event)
			events.append(event)
		if date%Pages.LIVE_INTERVAL==0: Pages.roll_profile(p,true,true)
		if date==24:
			assert(Pages.packed(growth) and Pages.packed(p.condition))
			held=Save.HistorySnapshot.profile(p)
			proof=var_to_bytes(held)
	var portable:=Pages.portable_profile(p)
	var expected:=p.duplicate()
	expected["development"]=growth.duplicate()
	expected.development.erase(Pages.FIELD)
	expected.development.history_v1=original
	expected["condition"]={"history":events,"history_schema_version":1}
	assert(_same_values(portable,expected))
	for date in range(1,151):
		assert(_same_values(Growth.history_at(growth,date),Growth.history_at(expected.development,date)))
	var restored:=[JSON.parse_string(Save.Rows.encode(Save.Rows.PLAYERS,p))]
	assert(Save.Rows.restore(Save.Rows.PLAYERS,restored))
	assert(restored[0]==JSON.parse_string(JSON.stringify(expected,"",true,true)))
	growth.attributes.aim+=1.0
	Growth.record_history(p,11)
	Growth.record_history(p,12)
	assert(Growth.history_at(growth,11).attributes.aim==growth.attributes.aim)
	assert(_same_values(Growth.history_at(growth,13),Growth.history_at(expected.development,13)))
	assert(proof==var_to_bytes(held))
	print("PASS live diaries, precise values, archival lookup, late insert and correction")

func _run() -> void:
	_links()
	_diaries()
	quit()
