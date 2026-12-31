extends "res://scripts/elo_graph.gd"

# A calendar axis, not a match index. Reuse EloGraph's rating bounds, but
# connect only adjacent observed days and paint the slider cursor separately.
const HUD=preload("res://scripts/faceit_profile_hud.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Links=preload("res://scripts/link_faceit_connections.gd")
const Chronicle=preload("res://scripts/npc_career_history.gd")

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _number(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)): return -1
	if float(value)<0.0 or float(value)>2147483647.0 or floorf(float(value))!=float(value): return -1
	return int(value)

# Only the selected account's retained matches. A scoreboard ELO can be the
# pre-match value: use elo_after, or CareerStats' explicit post-match archive.
static func _matches(points: Dictionary,rows: Variant,own_archive: bool,context: Dictionary) -> void:
	if not rows is Array: return
	for row in rows:
		if not row is Dictionary or row.has("prehistory_id") or bool(row.get("generated_history",false)): continue
		if row.get("id","you" if own_archive else "")!=context.id: continue
		if row.get("account_uid",context.uid)!=context.uid: continue
		var match_id:=str(row.get("profile_match_id",""))
		var stamp: Dictionary=_dict(_dict(context.stamps.get(match_id)).get(context.id))
		if stamp.is_empty():
			if not context.allow_legacy or context.stamps.has(match_id): continue
		elif stamp.get("account_uid")!=context.uid or stamp.get("slot")!=context.slot or stamp.get("owner_id")!=context.holder or stamp.get("operator_id")!=context.holder:
			continue
		var day:=_number(row.get("day"))
		if day<1: continue
		var card:=_dict(context.cards.get(match_id))
		if preload("res://scripts/ranked_match_rules.gd").invalid_legacy(card): continue
		var finish:=_number(row.get("finished_at",card.get("finished_at")))
		if finish>=(day-1)*1440: day=floori(float(finish)/1440.0)+1
		if day<context.first or day>=context.today: continue
		var rating:=_number(row.get("elo" if own_archive else "elo_after"))
		if rating>=0: points[day]=rating

# Called once in the profile's synchronous render. Return only dated numbers;
# no verification ledger, personal profile or account identifier survives.
static func observations(c: Dictionary,p: Dictionary,verification: Dictionary,person_visible: bool,first: int,today: int) -> Dictionary:
	var id:=str(p.get("id",""))
	if id.is_empty() or p.has("retired_day") or bool(p.get("retired",false)) or bool(p.get("faceit_no_account",false)): return {}
	var own:=id=="you"
	var alias:=id.begins_with("npc_alt_") or bool(p.get("is_alias",false))
	var inventory:=_dict(c.get("faceit_accounts"))
	var slot:=str(p.get("account_id","")) if own else id
	var account:=p
	if own:
		if slot.is_empty() or slot!=inventory.get("active") or not bool(inventory.get("signed_in",true)): return {}
		account=_dict(_dict(inventory.get("own")).get(slot))
	elif alias:
		account=_dict(_dict(inventory.get("npc")).get(slot))
		if account.get("id")!=id or account.has("retired_day"): return {}
	if account.is_empty() or bool(account.get("locked",false)) or bool(account.get("darknet_contract",false)): return {}
	var uid:=str(account.get("account_uid","")) if own else Links.faceit_profile_uid(p)
	if uid.is_empty() or uid!=uid.strip_edges() or (alias and account.get("account_uid",slot)!=uid): return {}
	var verified:=_dict(_dict(verification.get("accounts")).get(uid))
	if verified.get("account_uid")!=uid or verified.get("slot")!=slot or bool(verified.get("loan",true)) or verified.get("holder_id")!=verified.get("owner_id"): return {}
	if not alias and verified.get("owner_id")!=id: return {}
	if alias and account.get("owner")!=verified.get("holder_id"): return {}
	if alias or (own and slot!="main"):
		first=maxi(first,_number(account.get("created")))
	elif not own:
		first=maxi(first,_number(account.get("faceit_account_created")))
	var points: Dictionary={}
	# Weekly samples belong to the person, NOT to a transferable FACEIT slot.
	# Require the existing identity gate and an unchanged native primary.
	# Alias profiles can contain the owner's chronicle: never read it there.
	var native_npc:=not own and not alias and person_visible and uid=="faceit_primary_"+id and not p.has("faceit_account_payload") and not bool(p.get("account_buyer",false)) and not _dict(c.get("faceit_ranked_chemistry_epochs")).has(id)
	if native_npc:
		var book:=_dict(p.get("career_chronicle"))
		if book.get("version") in [1,Chronicle.VERSION]:
			var samples:=Chronicle._packed_samples(book.get("samples"))
			for i in range(0,samples.size()-2,3):
				var day:=samples[i]
				if day>=first and day<today and samples[i+1]>=0: points[day]=samples[i+1]
	# Public match results for an unlinked, reassigned or alternate account
	# require a matching slot + immutable UID. Never infer identity by nickname.
	var archive:=_dict(c.get("profile_match_archive"))
	var context:={"id":id,"slot":slot,"uid":uid,"first":first,"today":today,
		"holder":verified["holder_id"],"stamps":_dict(archive.get("identity_by_match")),"cards":_dict(archive.get("maps")),
		"allow_legacy":native_npc or (own and uid=="faceit_you_"+slot)}
	if own: _matches(points,c.get("match_archive"),true,context)
	_matches(points,p.get("history"),false,context)
	var current:=_number(c.get("elo") if own else p.get("elo"))
	if current>=0 and first<=today: points[today]=current
	return points

class Cursor extends Control:
	var target:=1.0
	var observed:=Vector2(-1.0,-1.0)
	func _draw() -> void:
		var span:=maxf(0.0,size.x-22.0)
		var x:=11.0+span*target
		draw_line(Vector2(x,1),Vector2(x,size.y-1),Color("#ff8b45"),1.5,true)
		if observed.x<0.0: return
		var dot:=Vector2(11.0+span*observed.x,7.0+maxf(0.0,size.y-14.0)*observed.y)
		draw_circle(dot,6.0,Color("#211e1c"),true,-1,true)
		draw_circle(dot,4.0,Color("#ffd09c"),true,-1,true)

var _days: Array=[]
var _first:=1
var _today:=1
var _bounds:=Vector2(0,25)
var _cursor:=Cursor.new()
var _ru:=true
var _comparison: Label
var _change: Label

func _ready() -> void:
	super()
	custom_minimum_size.y=58.0 if _days.size()>1 else 0.0

func mount(ui,parent: Control,first: int,today: int,points: Dictionary) -> void:
	_cursor.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_cursor)
	_cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name="ScoutEloTrail"
	_ru=ui.ui_language=="ru"
	_first=first
	_today=today
	_days=points.keys()
	_days.sort()
	for day in _days: values.append(float(points[day]))
	_bounds=chart_bounds()
	var summary:=HFlowContainer.new()
	summary.name="ScoutEloSummary"
	summary.add_theme_constant_override("h_separation",15)
	summary.add_theme_constant_override("v_separation",3)
	parent.add_child(summary)
	var title:=HUD.label(ui,summary,"FACEIT ELO",13,HUD.CYAN,true)
	title.mouse_filter=Control.MOUSE_FILTER_PASS
	title.tooltip_text="Только сохранённые значения. Если за выбранный день нет записи, показана последняя более ранняя дата." if _ru else "Only recorded ratings. Missing dates show the most recent earlier observation."
	var current:=str(points[today]) if points.has(today) else "—"
	HUD.label(ui,summary,("Сейчас · %s   %s" if _ru else "Now · %s   %s")%[Calendar.date_text(today),current],14,HUD.WHITE,true)
	_comparison=HUD.label(ui,summary,"",13,HUD.MUTED,true)
	_comparison.name="ScoutEloComparison"
	_change=HUD.label(ui,summary,"",14,HUD.MUTED,true)
	_change.name="ScoutEloChange"
	if _days.size()>1:
		var limits:=HUD.label(ui,summary,("Мин. %d   ·   Макс. %d" if _ru else "Min. %d   ·   Max. %d")%[int(values.min()),int(values.max())],12,HUD.MUTED)
		limits.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		limits.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	visible=_days.size()>1
	parent.add_child(self)

func _x(day: int) -> float:
	return float(day-_first)/maxf(1.0,float(_today-_first))

func _point(i: int) -> Vector2:
	return Vector2(_x(int(_days[i])),(_bounds.y-values[i])/(_bounds.y-_bounds.x))

func select_day(day: int) -> void:
	# The sorted series is fixed for this render. The cursor and two labels
	# change on drag; no archive scan, full chart repaint or page rebuild.
	var pos:=_days.bsearch(day,false)-1
	var current:=not _days.is_empty() and int(_days[-1])==_today
	var index:=0 if day==_today and current and _days.size()>1 else pos
	var compare:=index>=0 and int(_days[index])<_today
	if compare:
		var date:=Calendar.date_text(int(_days[index]))
		var title:="Первая запись" if _ru else "First record"
		if day!=_today or not current:
			title=("На дату" if _ru else "Selected") if int(_days[index])==day else ("Ранее" if _ru else "Last known")
		_comparison.text="%s · %s   %d"%[title,date,int(values[index])]
	else:
		_comparison.text=("Только одна запись" if _ru else "One record only") if day==_today and current else ("На эту дату нет данных" if _ru else "No data on this date")
	var delta:=int(values[-1]-values[index]) if current and compare else 0
	_change.text=("Δ с той даты   %+d" if _ru else "Δ since then   %+d")%delta if current and compare else "Δ  —"
	_change.add_theme_color_override("font_color",HUD.GREEN if delta>0 else (HUD.RED if delta<0 else HUD.MUTED))
	_cursor.target=_x(day)
	_cursor.observed=_point(pos) if pos>=0 else Vector2(-1.0,-1.0)
	_cursor.queue_redraw()

func _draw() -> void:
	if _days.size()<2: return
	var span:=maxf(0.0,size.x-22.0)
	var height:=maxf(0.0,size.y-14.0)
	for y in [7.0,7.0+height*0.5,7.0+height]:
		draw_line(Vector2(11,y),Vector2(size.x-11,y),Color("#3a4148"),1.0)
	var last:=Vector2.ZERO
	for i in range(_days.size()):
		var sample:=_point(i)
		var dot:=Vector2(11.0+span*sample.x,7.0+height*sample.y)
		draw_line(Vector2(dot.x,size.y-4.0),dot,Color(HUD.CYAN,0.16),2.0)
		if i>0 and int(_days[i])-int(_days[i-1])==1:
			draw_line(last,dot,HUD.CYAN,2.0,true)
		draw_circle(dot,2.7,HUD.CYAN,true,-1,true)
		last=dot
