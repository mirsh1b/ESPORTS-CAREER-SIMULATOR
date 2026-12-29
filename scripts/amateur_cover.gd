extends RefCounted

const A=preload("res://scripts/faceit_accounts.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const R=preload("res://scripts/amateur_roster.gd")
const Inbox=preload("res://scripts/link_private_inbox.gd")
const Contacts=preload("res://scripts/faceit_npc_contacts.gd")
const Format=preload("res://scripts/amateur_format.gd")
const Moderation=preload("res://scripts/faceit_moderation.gd")
const MARGIN:=200
const TIME:=Activity.LifeTime.FIXTURE_TIME

# Use the five registered IDs even when two seats need cover. Never average
# a replacement or the currently selected secondary account into the limit.
static func team_average(c:Dictionary,entry:Dictionary)->int:
	var total:=0
	for id in entry.roster:
		total+=int(A.primary(c,"elo",650)) if id=="you" else int(A.owner(c,id).get("elo",650))
	return floori(total/5.0)

static func _contacts(c:Dictionary,entry:Dictionary)->Dictionary:
	var known:={}
	var denied:={}
	var index:=Contacts.index(c)
	for id in entry.roster:
		var mate:Dictionary={} if id=="you" else A.owner(c,id)
		var social:Dictionary=A.primary(c,"faceit_social",{}) if id=="you" else Contacts.social(mate)
		var link:=Inbox.existing_state(c,id)
		for book in [social,link]:
			for peer in book.get("blocked",[])+book.get("muted",[]): denied[peer]=true
			for peer in book.get("friends",[])+book.get("contacts",[]): known[peer]=true
			for peer in book.get("shared_matches",{}):
				if int(book.shared_matches[peer].get("played",0))>0: known[peer]=true
			for peer in book.get("dm_threads",{}):
				if not book.dm_threads[peer].is_empty(): known[peer]=true
		if id=="you": continue
		var life:Dictionary=mate.get("career_life",{})
		for peer in life.get("relations",{}):
			if float(life.relations[peer])>0: known[peer]=true
		for peer in life.get("social_bonds",{}):
			var bond:Dictionary=life.social_bonds[peer]
			if bond.get("status")=="FRIEND" or (int(bond.get("games",0))>0 and bond.get("status")!="FORMER"):
				known[peer]=true
		for peer in Contacts.slots(c,mate,index,int(c.day)):
			if peer=="you" or A.owner_id(peer)!=peer: continue
			var contact:=Contacts.row(c,mate,A.owner(c,peer),int(c.day))
			if contact.get("status")!="FORMER" and int(contact.get("cooldown",0))<=int(c.day): known[peer]=true
	if entry.get("key","")=="player" and R.active(c):
		for id in c.pro_career.amateur.get("reserves",[]): known[id]=true
	for peer in denied: known.erase(peer)
	return known

static func offer(c:Dictionary,e:Dictionary,entry:Dictionary,out:Dictionary,why:String,live:Array,used:Dictionary)->Dictionary:
	var day:=int(e.day)
	var avg:=team_average(c,entry)
	var limit:=avg+MARGIN
	if bool(e.get("rookie",c.get("pro_career",{}).get("amateur_circuit",{}).get("archive",[]).is_empty())): limit=mini(limit,999)
	var busy:=Activity.faceit_busy_index(c)
	var home:Array=c.get("pro_career",{}).get("amateur",{}).get("roster",[])
	var reserves:Array=c.pro_career.amateur.get("reserves",[]) if R.active(c) else []
	var pool:Array=[]
	for id in _contacts(c,entry):
		if id in reserves and entry.get("key","")!="player": continue
		if used.has(id) or busy.has(id) or id in home or not R.membership_reason(c,id).is_empty(): continue
		var p:=A.owner(c,id)
		var elo:=int(p.get("elo",0))
		if elo<=0 or elo>limit or not p.has("career_life") or bool(p.get("faceit_no_account",false)): continue
		if Moderation.banned(c,id,day) or Activity.fixture_unavailable(c,p,day,TIME,live,true): continue
		if Activity.cup_overlaps(p,day,TIME,100*Format.best_of(e)): continue
		var other:=Contacts.social(p)
		var link:=Inbox.existing_state(c,id)
		if entry.roster.any(func(member):return member in other.get("blocked",[]) or member in link.get("blocked",[])): continue
		var cost:=absi(elo-avg)+(0 if p.get("preferred_role")==out.get("preferred_role") else 100)
		if id in reserves: cost-=500
		pool.append({"id":id,"name":str(p.name),"elo":elo,"role":str(p.get("preferred_role","")),"cost":cost})
	pool.sort_custom(func(x,y):return x.cost<y.cost if x.cost!=y.cost else x.id<y.id)
	return {"team":entry.name,"title":e.name,"out":out.id,"missing":str(out.name),"why":why,"avg":avg,"limit":limit,"candidates":pool.slice(0,3),"bo":Format.best_of(e)}
