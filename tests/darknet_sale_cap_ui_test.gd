extends SceneTree
# Use the actual sale panel and button signals with a synthetic local career.
const Data = preload("res://scripts/game_data.gd")
const Preview = preload("res://scripts/darknet_preview.gd")
const Trade = preload("res://scripts/darknet_trade.gd")
const SaleView = preload("res://scripts/darknet/market.gd")

class Host extends Control:
	func _set_social_tab(_page: String) -> void:
		pass

class Front:
	var host: Control
	var c: Dictionary
	var posted := false
	var attempted_amount := 0

	func _host_busy() -> bool:
		return false

	func _trade(kind: String, uid: String, amount: int, confirmed: bool=false) -> void:
		assert(kind=="publish")
		attempted_amount=amount
		posted=Trade.publish(c,"you",uid,amount,int(c["day"]),confirmed)

class Desk extends Control:
	var route := "tag"
	var active := {}
	var lw := 980.0
	var rw := 520.0
	var right := 1006.0
	var body: Control
	var valid_form: Callable
	var c: Dictionary
	var state := {"own":0}
	var own: Array
	var ui: Front

	func go(_page: String) -> void:
		pass

	func refresh() -> void:
		pass

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not _case(2000,1500,59,189,"$189",true) or not _case(2000,1500,60,597,"$597",false) or not _case(3500,3500,29,3672,"$3 672",false):
		push_error("AnyELO sale-cap fixture did not finish")
		quit(1)
		return
	print("PASS: AnyELO sale maximum matches actual listing rules at 49/50 and on a regular account.")
	quit()

func _case(elo: int, base: int, matches: int, cap: int, price_label: String, provisional: bool) -> bool:
	var c:=Data.fresh_career()
	c["elo"]=elo
	c["matches"]=matches
	c["day"]=30
	c["darknet_boosted_elo"]=elo-base
	c["darknet_boost_base_elo"]=base
	c["darknet_boost_match_start"]=10
	c["pro_career"]={"balance":211}
	c["darknet_drafts"]={"sale":{"main":{"amount":9000}}}
	var desk:=Desk.new()
	root.add_child(desk)
	desk.body=Control.new()
	desk.add_child(desk.body)
	desk.c=c
	desk.ui=Front.new()
	desk.ui.host=Host.new()
	desk.add_child(desk.ui.host)
	desk.ui.c=c
	desk.own=Preview.own_accounts(c)
	assert(desk.own.size()==1)
	SaleView.draw(desk)
	var maximum:=desk.find_child("DarknetSaleMax",true,false) as Button
	var label:=desk.find_child("DarknetSaleCap",true,false) as Label
	var field:=desk.find_child("DarknetSalePrice",true,false) as LineEdit
	var publish:=desk.find_child("DarknetSaveSale",true,false) as Button
	assert(is_instance_valid(maximum) and is_instance_valid(label) and is_instance_valid(field) and is_instance_valid(publish))
	assert(label.text=="Максимум  "+price_label and field.text==str(cap))
	assert(maximum.tooltip_text.contains("после 50 матчей")==provisional)
	assert(int(c["darknet_drafts"]["sale"]["main"]["amount"])==9000,"Opening the panel must not rewrite a draft")
	assert(publish.disabled)
	var checks:=desk.find_children("*","CheckBox",true,false)
	assert(checks.size()==1)
	var confirm:=checks[0] as CheckBox
	confirm.button_pressed=true
	field.text=str(cap+1)
	field.text_changed.emit(field.text)
	assert(publish.disabled,"The UI must refuse any value above the broker cap")
	var uid:=Trade.slot_uid(c,"you","main")
	assert(not Trade.publish(c,"you",uid,cap+1,30,true))
	maximum.pressed.emit()
	assert(field.text==str(cap) and not publish.disabled)
	publish.pressed.emit()
	assert(desk.ui.posted and desk.ui.attempted_amount==cap)
	assert(int(Trade.state(c)["listings"][uid]["price"])==cap and int(c["pro_career"]["balance"])==211)
	desk.queue_free()
	return true
