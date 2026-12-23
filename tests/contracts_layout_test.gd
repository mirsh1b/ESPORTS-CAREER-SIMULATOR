extends SceneTree
# Real widgets and routing, without startup, a generated world or save.
var host
var failed:=false

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool,reason: String) -> void:
	if not ok:
		failed=true
		push_error(reason)

func _layout(label: String) -> void:
	for i in 6: await process_frame
	var size: Vector2=host.page_container.size
	print("CONTRACTS ",label," ",size)
	_check(size.x<=host.page_scroll.size.x,label+" width")
	_check(host.career.day==33,"No clock changes")

func _click(key: String) -> void:
	var b:=host.find_child(key,true,false) as Button
	if b==null or not b.is_visible_in_tree() or b.disabled:
		_check(false,"Missing "+key)
		return
	b.pressed.emit()
	await _layout(key)

func _run() -> void:
	host=load("res://tests/contracts_layout_host.gd").new()
	host.active_page="CAREER"
	host.career=preload("res://scripts/game_data.gd").fresh_career()
	host.career.day=33
	host.page_scroll=ScrollContainer.new()
	host.page_container=VBoxContainer.new()
	host.add_child(host.page_scroll)
	host.page_scroll.add_child(host.page_container)
	host.page_container.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	host.theme=preload("res://scripts/cyber_design.gd").page_theme(host.active_page)
	root.add_child(host)
	host.add_child(preload("res://scripts/ui_text_readability.gd").new())
	var state:=preload("res://scripts/pro_career.gd").state(host.career)
	for width in [1940,960]:
		root.size=Vector2i(1920,1080) if width==1940 else Vector2i(1280,720)
		host.page_scroll.size=Vector2(width,930)
		host.set_meta("cyber_career_tab","DYNAMICS")
		host.set_meta("CareerDynamicsViews",0)
		host._build_career()
		await _layout("Overview")
		_check(host.page_container.size.y<=930,"Overview fits")
		if host.find_child("ContractSkills",true,false)!=null:
			await _click("ContractSkills")
			await _click("ContractSkills")
		for i in range(1,5):
			await _click("CareerDynamicsViewsTab"+str(i))
			if i==2 and width==960:
				await _click("ScoutTierT1")
				await _click("ScoutToggle_T1")
				_check(host.find_child("ScoutFactors_T1",true,false).is_visible_in_tree(),"Expanded T1")
		state.amateur={"name":"Проверка длинного имени команды и заголовков","roster":[],"matches":0,"wins":0,"titles":0}
		await _click("CareerTabAMATEUR")
		for key in ["INVITE","MIX","REPLIES","CUP","TEAM","SCHEDULE","PROMOTION"]: await _click("AmateurView"+key)
		state.amateur={}
		state.history=[{"day":31,"tag":"NAVI","opponent":"SPIRIT","won":true,"map":"NUKE","score":"13:9","rating":1.1}]
		state.transfer_history=[{"day":32,"from":"NAVI","to":"SPIRIT","fee":8700}]
		for key in ["PROGRESS","HONORS","HISTORY","MUSEUM","DYNAMICS"]:
			await _click("CareerTab"+key)
			if key=="HISTORY":
				for i in [1,2,0]: await _click("CareerHistoryTab"+str(i))
		state.contract={"tag":"ARCHIVE","tier":"T3","start":1,"end":67,"daily":20,"buyout":1200,"win_bonus":15}
		state.offers=[{"tag":"ARCHIVE","tier":"T3","expires":37,"duration":60,"daily":25,"buyout":1400}]
		state.invitations=[{"tag":"NAVI","expires":39}]
		await _click("CareerDynamicsViewsTab0")
		_check(host.page_container.size.y<=930,"Signed deal and LINK reminder fit in one view")
		await _click("CareerDynamicsViewsTab1")
		await _click("CareerFilterTRIALS")
		await _click("CareerFilterCONTRACTS")
		await _click("CareerDynamicsViewsTab4")
		await _click("CareerDynamicsViewsTab5")
		state.offers=[]
		state.contract={}
		state.invitations=[]
		host.page_container.get_child(0).free()
	_check(host.career.faceit_players.is_empty(),"No generated population")
	print("CONTRACT_LAYOUT ","FAIL" if failed else "PASS")
	quit(1 if failed else 0)
