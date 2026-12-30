extends SceneTree
## Isolated UI regression: no career, calendar advances, saves or matches.
const Prompt=preload("res://scripts/mix_match_prompt.gd")
var ui: Control
var result: Dictionary={}
var failures:=0

func _check(condition: bool, message: String) -> void:
	if condition: return
	failures+=1
	push_error(message)

func _initialize() -> void:
	call_deferred("_run")

func _frame_settle() -> void:
	for frame in range(4): await process_frame

func _request(fixture: Dictionary,warning: bool,reason: String) -> void:
	result["choice"]=await Prompt.ask(ui,fixture,warning,reason)

func _open(fixture: Dictionary,warning: bool=false,reason: String="") -> Prompt:
	result.clear()
	_request(fixture,warning,reason)
	await _frame_settle()
	var prompt:=ui.get_node_or_null("MixMatchPrompt") as Prompt
	assert(is_instance_valid(prompt) and prompt.visible and prompt._owns_modal_input())
	assert(prompt._screen.mouse_filter==Control.MOUSE_FILTER_STOP and prompt.get_viewport()==ui.get_viewport())
	_check_layout(prompt)
	return prompt

func _check_layout(prompt: Prompt) -> void:
	var viewport:=root.get_visible_rect().size
	_check(prompt._panel.size.x==mini(740,maxi(1,int(viewport.x)-48)) and prompt._panel.size.y==mini(410,maxi(1,int(viewport.y)-48)),"window must fill the bounded target")
	_check(prompt._panel.position.x>=0 and prompt._panel.position.y>=0,"window position must be on screen")
	_check(prompt._panel.position.x+prompt._panel.size.x<=viewport.x+1.0 and prompt._panel.position.y+prompt._panel.size.y<=viewport.y+1.0,"window must fit the viewport")
	var scroll:=prompt.find_child("MixMatchPromptScroll",true,false) as ScrollContainer
	var actions:=prompt.find_child("MixMatchPromptActions",true,false) as BoxContainer
	_check(is_instance_valid(scroll) and scroll.size.y>0.0,"scroll body must be visible")
	_check(is_instance_valid(actions) and not scroll.is_ancestor_of(actions),"actions must be outside scroll body")
	for child in actions.get_children():
		var button:=child as Button
		_check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled,"decision button must be visible and enabled")
		var rect:=button.get_global_rect()
		rect.position-=prompt._panel.global_position
		_check(rect.position.x>=0 and rect.position.y>=0,"button starts inside the window")
		_check(rect.end.x<=prompt._panel.size.x+1.0 and rect.end.y<=prompt._panel.size.y+1.0,"button ends inside the window")
	print("LINK_PROMPT_LAYOUT viewport=",viewport," window=",prompt._panel.size," position=",prompt._panel.position," actions=",actions.get_child_count())

func _closed(choice: bool) -> void:
	await _frame_settle()
	_check(result.has("choice") and result.get("choice") == choice,"decision must preserve result")
	_check(not is_instance_valid(ui.get_node_or_null("MixMatchPrompt")),"completed dialog must be removed")

var sample_career:Dictionary
func _pick(offer:Dictionary)->void:
	result["selected"]=await Prompt.choose(ui,offer,sample_career)

func _cover_test()->void:
	var offer:={"team":"Север","title":"FACEIT Community Clash","missing":"Mistral","why":"травма","bo":3,"avg":2200,"limit":2400,
		"candidates":[{"name":"CloudStep","role":"AWP","elo":2248,"id":"a"},{"name":"Volna","role":"RIFLER","elo":2180,"id":"b"},{"name":"NorthWind","role":"SUPPORT","elo":2136,"id":"c"}]}
	sample_career={"faceit_players":[]}
	for i in 3:
		var p:Dictionary=offer.candidates[i]
		p.id="npc_%04d"%(i+4)
		var history:=[]
		for j in 21:
			history.append({"kills":100 if j==0 else 21-i*2,"deaths":15+i,"rounds":25,"damage":2125-125*i,"rating":1.24-i*.11,"won":(j+i)%5<4-i})
		sample_career.faceit_players.append({"id":p.id,"name":p.name,"history":history,"matches":856-135*i})
	var source:=offer.duplicate(true)
	result.clear()
	_pick(offer)
	await _frame_settle()
	var popup:=ui.get_node("MixMatchPrompt") as Prompt
	var first:=popup.find_child("Candidate0",true,false)
	_check(first.find_child("Value",true,false).text=="21.0","AVG только по последним двадцати")
	_check(first.find_child("Portrait",true,false).texture!=null,"Портрет")
	for dims in [Vector2i(1280,720),Vector2i(2560,1440),Vector2i(1920,1080)]:
		root.size=dims
		await _frame_settle()
		var card_rect:=popup._panel.get_global_rect()
		_check(root.get_visible_rect().encloses(card_rect),"Панель замены должна помещаться на экране")
		var cancel:=popup.find_child("CoverDecline",true,false) as Button
		_check(card_rect.encloses(cancel.get_global_rect()),"Кнопка отказа должна оставаться видимой")
		for i in 3:
			var option:=popup.find_child("CoverCandidate%d"%i,true,false) as Button
			_check(option!=null and option.is_visible_in_tree() and popup.scroll.get_global_rect().encloses(option.get_global_rect()),"Кандидат в пределах окна")
		if DisplayServer.get_name()!="headless" and "--cover-frames" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			_check(root.size==dims,"Размер окна "+str(root.size))
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
			_check(root.get_texture().get_image().save_png("res://test-output/cover-%d.png"%dims.x)==OK,"Снимок выбора")
	(popup.find_child("CoverCandidate1",true,false) as Button).pressed.emit()
	await _frame_settle()
	_check(result.get("selected")=="npc_0005" and source==offer,"Выбор второго игрока")
	result.clear()
	offer.candidates.resize(1)
	sample_career.faceit_players[0].history=[{"kills":16,"deaths":0,"won":true}]
	_pick(offer)
	await _frame_settle()
	popup=ui.get_node("MixMatchPrompt")
	_check(popup.find_child("Sample",true,false).text.ends_with("1 ИЗ 20"),"Неполная история")
	var values:=popup.find_children("Value","Label",true,false)
	_check(values[0].text=="16.0" and values[1].text=="—" and values[2].text=="—","Ноль смертей и неизвестный урон")
	(popup.find_child("CoverCandidate0",true,false) as Button).pressed.emit()
	await _frame_settle()
	result.clear()
	sample_career.faceit_players[0].history=[]
	offer.candidates[0].name="Сверхдлинный ник для проверки обрезки"
	_pick(offer)
	await _frame_settle()
	popup=ui.get_node("MixMatchPrompt")
	_check(popup.find_child("Sample",true,false).text.contains("НЕТ МАТЧЕЙ"),"Пустая история")
	_check(popup.find_child("CoverCandidate1",true,false)==null,"Без заполнения случайными игроками")
	popup.close_requested.emit()
	_check(result.is_empty(),"Отказ нужно подтвердить")
	popup.close_requested.emit()
	await _frame_settle()
	_check(result.get("selected")=="","Подтверждённый отказ")
	result.clear()
	offer.candidates.clear()
	_pick(offer)
	await _frame_settle()
	popup=ui.get_node("MixMatchPrompt")
	(popup.find_child("CoverUnavailable",true,false) as Button).pressed.emit()
	await _frame_settle()
	_check(result.get("selected")=="","Нет кандидатов")
	print("PASS captain prompt, three sizes, second option, one contact, decline, empty list")

func _run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.gui_embed_subwindows=true
	root.content_scale_size=Vector2i(2133,1200)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.size=Vector2i(1918,989)
	ui=Control.new()
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _frame_settle()
	var fixture: Dictionary={"team":"Группа QA","title":"Скрим против тестовой команды","details":"BO1  ·  11.07.2027 18:00","maps":1,"cup":false,"cost":16,"energy":78}
	var original:=fixture.duplicate(true)
	var prompt:=await _open(fixture,true)
	(prompt.find_child("MixMatchPromptAcknowledge",true,false) as Button).pressed.emit()
	await _closed(true)
	prompt=await _open(fixture,false,"Не хватает энергии на матч.")
	(prompt.find_child("MixMatchPromptContinue",true,false) as Button).pressed.emit()
	await _closed(false)
	prompt=await _open(fixture)
	root.size=Vector2i(1280,720)
	await _frame_settle()
	_check_layout(prompt)
	root.size=Vector2i(2560,1440)
	await _frame_settle()
	_check_layout(prompt)
	(prompt.find_child("MixMatchPromptJoin",true,false) as Button).pressed.emit()
	await _closed(true)
	# Long content must scroll without covering the only decision buttons.
	var long_fixture:=fixture.duplicate(true)
	long_fixture["title"]="Турнир с длинным названием ".repeat(75)
	prompt=await _open(long_fixture)
	var scroll:=prompt.find_child("MixMatchPromptScroll",true,false) as ScrollContainer
	_check(scroll.get_v_scroll_bar().max_value>scroll.size.y,"long content must be scrollable")
	prompt.close_requested.emit()
	await _frame_settle()
	_check(prompt.visible and result.is_empty(),"first decline must not finish the prompt")
	var skip:=prompt.find_child("MixMatchPromptDecline",true,false) as Button
	_check(skip.text=="Да, пропустить","second decline must ask for confirmation")
	prompt.close_requested.emit()
	await _closed(false)
	# Explicitly pressing the decline button also needs two steps.
	prompt=await _open(fixture)
	skip=prompt.find_child("MixMatchPromptDecline",true,false) as Button
	skip.pressed.emit()
	_check(prompt.visible and result.is_empty(),"first decline must not finish the prompt")
	skip.pressed.emit()
	await _closed(false)
	_check(fixture==original,"fixture must be unchanged")
	await _cover_test()
	if failures>0:
		quit(1)
		return
	print("PASS LINK match prompt: bounded layout, resized viewport, scroll, join/skip/close and no fixture changes")
	quit()
