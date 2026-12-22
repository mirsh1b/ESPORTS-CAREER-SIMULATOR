extends "res://scripts/cybershoke_ui/kit.gd"

static func _weapon_category(root: Control, weapon: String, active: Dictionary) -> void:
	# The selector can be one packet ahead of the equipped item. A packet
	# belongs only to the weapon under which it settled, even while browsing
	# another server. Never use total HS or the old row for this card.
	var category := _server_control(root,"DMWeaponCategory") as Label
	if not is_instance_valid(category) or category.is_queued_for_deletion(): return
	var connected := not active.is_empty()
	var splits: Variant = active.get("weapon_stats")
	var selected: Variant = splits.get(weapon) if splits is Dictionary else null
	var kills := int(selected.get("k",-1)) if selected is Dictionary else -1
	var heads := int(selected.get("hs",-1)) if selected is Dictionary else -1
	var prior: Variant = category.get_meta(&"dm_weapon_sample",false)
	if (prior is Array and prior.size()==4 and prior[0]==weapon and prior[1]==kills
			and prior[2]==heads and prior[3]==connected): return
	var kind := LoadoutArt.category(weapon)
	var caption := "ВИНТОВКА" if kind=="RIFLE" else ("СНАЙПЕР" if kind=="SNIPER" else "ПИСТОЛЕТ")
	var hint := ""
	if connected:
		caption += " · HS "+DMScores.hs_percent(kills,heads)
		hint = "HS только с этим оружием за текущую сессию"
	_stable_ink(category,LoadoutArt.tint(weapon))
	if category.text!=caption: category.text=caption
	if category.tooltip_text!=hint: category.tooltip_text=hint
	category.set_meta(&"dm_weapon_sample",[weapon,kills,heads,connected])

static func _render_training(ui,s: Dictionary,active: Dictionary,connected: bool) -> void:
	var c: Dictionary = ui.career
	var root: Control = ui.page_container
	var status := _server_control(root,"DMStatus") as Label
	var caption := _map_status(ui,active,connected)
	if status.text!=caption: status.text=caption
	var preview := _server_control(root,"DMWeaponPreview") as TextureRect
	if is_instance_valid(preview): preview.texture=LoadoutArt.texture(ui.dm_weapon)
	var lighting := _server_control(root,"DMWeaponGlow") as TextureRect
	if is_instance_valid(lighting): lighting.texture=LoadoutArt.glow(ui.dm_weapon)
	var weapon_name := _server_control(root,"DMWeaponName") as Label
	if is_instance_valid(weapon_name): weapon_name.text=ui.dm_weapon
	var energy := _server_control(root,"DMEnergy") as Label
	energy.text = "Энергия %d / 100"%int(Calendar.state(c)["energy"])
	var fatigue_label := _server_control(root,"DMFatigue") as Label
	if is_instance_valid(fatigue_label):
		var fatigue_value := float(Form.ensure(c)["fatigue"])
		fatigue_label.text="Усталость %.0f/100"%fatigue_value
		var fatigue_bar := _server_control(root,"DMFatigueBar") as ProgressBar
		if is_instance_valid(fatigue_bar): fatigue_bar.value=fatigue_value
		_stable_ink(fatigue_label,Color("#ffad6e") if fatigue_value>=35.0 else Color("#e6bc92"))
	(_server_control(root,"DMEnergyBar") as ProgressBar).value = float(Calendar.state(c)["energy"])
	var stat := _server_control(root,"DMSessionStats") as Label
	var summary: Dictionary = active if connected else s["last_session"]
	var values: Array[Label] = []
	for key in ["K","D","KD","HS"]:
		values.append(_server_control(root,"DMLiveValue"+key) as Label)
	_session_numbers(stat,values,summary,connected)
	var rhythm_label := _server_control(root,"DMRhythm") as Label
	if is_instance_valid(rhythm_label):
		var rhythm: Dictionary = summary.get("rhythm",{}) if summary.get("rhythm",{}) is Dictionary else {}
		rhythm_label.visible = connected or not rhythm.is_empty()
		var rhythm_line := _server_control(root,"DMRhythmLine") as Control
		if is_instance_valid(rhythm_line): rhythm_line.visible=rhythm_label.visible
		rhythm_label.text = "Форма: ожидание первой перестрелки" if rhythm.is_empty() else _rhythm_text(ui,rhythm)
		if not rhythm.is_empty():
			rhythm_label.modulate=Color.WHITE
		_stable_ink(rhythm_label,Color("#ff8b9b") if rhythm.get("phase")=="FADING" else ICE)
	var warmup := _server_control(root,"DMWarmup") as Label
	if is_instance_valid(warmup):
		var status_now := preload("res://scripts/dm_warmup_view.gd").describe(c)
		if warmup.text!=status_now["line"]: warmup.text=status_now["line"]
		if warmup.tooltip_text!=status_now["tip"]: warmup.tooltip_text=status_now["tip"]
		warmup.mouse_filter=Control.MOUSE_FILTER_PASS
		_stable_ink(warmup,GREEN if status_now["active"] else MUTED)
	var program: Dictionary = s.get("program",{})
	if program.get("status","")=="TRAINING":
		var info := _server_control(root,"DMOpeningStatus") as Label
		if is_instance_valid(info): _opening_status(ui,info,program,active)
	var gains := _server_control(root,"DMGains") as Label
	var keys := DM.focus(ui.dm_weapon,ui.dm_style)
	var lines: Array[String] = []
	for key in keys:
		var value := float(active.get("gain",{}).get(key,0.0)) if connected else 0.0
		lines.append(skill_name(ui,str(key))+(" +%.3f"%value if connected else ""))
	gains.text = "Лимит обучения: %.2f ед. осталось"%Attributes.remaining_practice(c)
	gains.tooltip_text="Развиваем: "+" · ".join(lines)
	var attributes: Dictionary=Attributes.ensure(c)["attributes"]
	for i in range(3):
		var cell := _server_control(root,"DMSkillCell%d"%i) as PanelContainer
		if not is_instance_valid(cell): continue
		cell.visible=i<keys.size()
		if i>=keys.size(): continue
		var key := str(keys[i])
		var skill := cell.find_child("DMSkillTitle%d"%i,true,false) as Label
		var value := cell.find_child("DMSkillValue%d"%i,true,false) as Label
		skill.text=skill_name(ui,key)
		value.text="+%.3f"%float(active.get("gain",{}).get(key,0.0)) if connected else "%.1f"%float(attributes.get(key,0.0))
		cell.tooltip_text="Прирост за текущую сессию" if connected else "Текущий уровень навыка"
	var notice := _server_control(root,"DMNotice") as Label
	var reason := DM._training_reason(c,1) if connected else DM.reason(c)
	var blocked := _why(ui,reason)
	if ui.match_busy:
		blocked="Сначала заверши текущий матч."
	elif ui.planner_running or (ui.activity_busy and not connected and not ui.dm_waiting):
		blocked="Сначала заверши текущее действие."
	var message := str(ui.dm_notice).strip_edges()
	if not blocked.is_empty() and not message.contains(blocked):
		message = blocked if message.is_empty() else message+" · "+blocked
	if stat.has_meta(&"dm_pending_choice"): stat.remove_meta(&"dm_pending_choice")
	if connected and active.get("queued_setup") is Dictionary:
		var pending: Dictionary=active["queued_setup"]
		var next_weapon := str(pending.get("weapon",""))
		var next_style := str(pending.get("style",""))
		stat.set_meta(&"dm_pending_choice",[next_weapon,next_style,weakref(notice),message])
		var setup_note := "После текущего эпизода: %s · %s"%[next_weapon,style_name(ui,next_style)]
		message=setup_note if message.is_empty() else message+" · "+setup_note
	notice.text=message if not message.is_empty() else "1 ед. энергии за 3 мин. Для роста навыков нужна полная минута хотя бы с двумя соперниками."
	var join := _server_control(root,"DMJoin") as Button
	if is_instance_valid(join):
		_stable_ink(notice,Studio.GOLD if not blocked.is_empty() else MUTED)
		join.text="Подключиться" if DM.can_join(c,ui.dm_server) else "Встать в очередь"
		var allow_choice: bool=reason=="AIM_CUP" and not ui.match_busy and not ui.planner_running and not ui.activity_busy
		join.disabled=not allow_choice and (not reason.is_empty() or not blocked.is_empty())
		SharedSkin.set_button_hint(join,"Сначала откроется выбор по заявке на кубок AIM." if allow_choice else blocked)
		var pro := _server_control(root,"DMJoinPro") as Button
		if is_instance_valid(pro):
			var elite := DM.tier(c)=="ELITE"
			pro.disabled=join.disabled or not elite
			var pro_hint := blocked
			if not elite: pro_hint = "Требуется тариф ELITE." if blocked.is_empty() else "Требуется тариф ELITE. "+blocked
			SharedSkin.set_button_hint(pro,pro_hint)
