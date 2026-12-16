extends SceneTree
# Detached fixture for the actual account selector lookups, not a save parser.
const Data = preload("res://scripts/game_data.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Trade = preload("res://scripts/darknet_trade.gd")
const SHADOW := "res://tests/_inventory_ab_original_trade.gd"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not _parity(false) or not _parity(true) or not _npc():
		push_error("Owned slot fixture did not finish")
		quit(1)
		return
	if "owned-ab" in OS.get_cmdline_user_args() and not _benchmark():
		push_error("Owned slot A/B did not finish")
		quit(1)
		return
	print("PASS: AnyELO owned slot lookups, copy isolation and legacy UID parity.")
	quit()

func _maps(n: int) -> Array:
	var archive: Array=[]
	for i in range(n):
		archive.append({"number":i+1,"map":"mirage","won":i%3!=0,"kills":20,"deaths":16,"rounds":25,
			"rating":1.1,"damage":1800,"score":"13:12","opponent":"Synthetic",
			"board":[{"name":"Fixture","rounds":[1,2,3,4,5]}]})
	return archive

func _career(count: int, n: int, legacy: bool=false) -> Dictionary:
	var c:=Data.fresh_career()
	c["day"]=30
	var own: Dictionary={}
	for i in range(count):
		var key:="main" if i==0 else "alt_%d"%i
		var account:=Accounts._fresh()
		account["elo"]=1450+i*50
		account["matches"]=n
		account["match_archive"]=_maps(n)
		account["faceit_history"]=account["match_archive"].slice(maxi(0,n-20))
		account["faceit_social"]={"friends":["fixture_contact_%d"%i]}
		account["darknet_boosted_elo"]=120 if i==2 else 0
		account["darknet_boost_base_elo"]=account["elo"]-account["darknet_boosted_elo"]
		account["darknet_boost_match_start"]=maxi(0,n-20)
		if i==0:
			for field in Accounts.ACCOUNT_KEYS:
				if account.has(field): c[field]=account[field]
			account={}
		var row: Dictionary={"name":"Fixture %d"%i,"created":2+i,"data":account,
			"locked":i==1,"darknet_contract":i==1}
		if not legacy: row["account_uid"]="fixture_owned_%d"%i
		own[key]=row
	c["faceit_accounts"]={"active":"main","own":own,"npc":{},"account_schema_v4":not legacy,"account_schema_v5":not legacy}
	return c

func _parity(legacy: bool) -> bool:
	var a:=_career(5,35,legacy)
	var b:=a.duplicate(true)
	var rows:=Trade.inventory(a,"you")
	assert(rows.size()==5)
	var keys: Array=[]
	for row in rows:
		var slot:=str(row["slot"])
		var uid:=str(row["uid"])
		keys.append(uid)
		assert(Trade.slot_uid(b,"you",slot)==uid)
		var selected:=Trade.find(b,"you",uid)
		assert(var_to_bytes(selected)==var_to_bytes(row),"Lookup must return the exact complete inventory record")
		assert(selected["locked"]==(slot=="alt_1") and selected["darknet_contract"]==(slot=="alt_1"))
		selected["data"]["match_archive"][0]["board"][0]["rounds"].append(42)
		assert(Trade.find(b,"you",uid)["data"]["match_archive"][0]["board"][0]["rounds"]==[1,2,3,4,5])
	assert(Trade.slot_uid(b,"you","missing").is_empty() and Trade.find(b,"you","missing").is_empty())
	assert(var_to_bytes(a)==var_to_bytes(b),"Legacy migration and ordinary reads must yield the same saved bytes")
	# Preserve the existing first-in-inventory behavior without rewriting duplicates.
	b["faceit_accounts"]["own"]["alt_4"]["account_uid"]=keys[0]
	assert(Trade.find(b,"you",keys[0])["slot"]=="main")
	assert(Trade.slot_uid(b,"you","alt_4")==keys[0])
	# Reacquiring a local slot can replace its immutable UID. Do not retain
	# the previous record or carry its locked/history projection forward.
	var replacement: Dictionary=b["faceit_accounts"]["own"]["alt_4"].duplicate(true)
	replacement["account_uid"]="fixture_replacement_alt_4"
	replacement["data"]["elo"]=1912
	replacement["locked"]=true
	b["faceit_accounts"]["own"]["alt_4"]=replacement
	var bytes:=var_to_bytes(b)
	assert(Trade.find(b,"you",keys[4]).is_empty())
	assert(Trade.slot_uid(b,"you","alt_4")=="fixture_replacement_alt_4")
	var found:=Trade.find(b,"you","fixture_replacement_alt_4")
	assert(found["slot"]=="alt_4" and found["locked"] and found["data"]["elo"]==1912)
	assert(var_to_bytes(b)==bytes,"Replacement/UID lookups must not rewrite a save")
	return true

func _npc() -> bool:
	var c:=_career(1,10)
	var id:="npc_9438"
	c["faceit_players"]=[{"id":id,"name":"Fixture NPC","elo":1500,"history":_maps(4)}]
	var uid:=Trade.slot_uid(c,id,id)
	assert(uid=="faceit_primary_"+id)
	var entry:=Trade.find(c,id,uid)
	var rows:=Trade.inventory(c,id)
	assert(rows.size()==1 and entry==rows[0] and entry["data"]["elo"]==1500)
	return true

func _visit(model: Variant,c: Dictionary,slot: String,reps: int) -> Dictionary:
	var found: Dictionary={}
	var before:=Time.get_ticks_usec()
	for _i in range(reps):
		var uid: String=model.slot_uid(c,"you",slot)
		found=model.find(c,"you",uid)
	return {"time_us":Time.get_ticks_usec()-before,"row":found}

func _benchmark() -> bool:
	var original: Script=load(SHADOW)
	assert(original!=null and original.can_instantiate())
	for row in [["fresh_one",1,0,"main",48],["one_mature",1,200,"main",10],
			["ordinary_three",3,40,"alt_2",12],["mature_five",5,200,"alt_4",6]]:
		var before:=_career(int(row[1]),int(row[2]))
		var after:=before.duplicate(true)
		# Prime both real endpoints and materialize their lazy startup defaults before the timing.
		var a:=_visit(original,before,str(row[3]),1)
		var b:=_visit(Trade,after,str(row[3]),1)
		assert(not a["row"].is_empty() and var_to_bytes(a["row"])==var_to_bytes(b["row"]))
		assert(var_to_bytes(before)==var_to_bytes(after))
		var old_us: Array=[]
		var new_us: Array=[]
		var reps:=int(row[4])
		for i in range(20):
			if i%2==0:
				a=_visit(original,before,str(row[3]),reps)
				b=_visit(Trade,after,str(row[3]),reps)
			else:
				b=_visit(Trade,after,str(row[3]),reps)
				a=_visit(original,before,str(row[3]),reps)
			assert(var_to_bytes(a["row"])==var_to_bytes(b["row"]))
			old_us.append(a["time_us"])
			new_us.append(b["time_us"])
		assert(var_to_bytes(before)==var_to_bytes(after))
		print("ANYELO_OWNED_AB ",JSON.stringify({"phase":row[0],"accounts":row[1],"archive_each":row[2],
			"repeats":reps,"old_us":old_us,"new_us":new_us}))
	return true
