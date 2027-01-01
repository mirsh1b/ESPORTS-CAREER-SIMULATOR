extends RefCounted

const OverlayText=preload("res://scripts/ui_text_readability.gd")
const Desk=preload("res://scripts/link_workspace_ui.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Levels=preload("res://scripts/faceit_level_badge.gd")
const Recent=preload("res://scripts/faceit_recent_stats.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const ROLES={"AWP":"Снайпер","ENTRY":"Энтри","IGL":"Капитан","RIFLER":"Рифлер","SUPPORT":"Поддержка"}
const BASE=Color("#192435")
const LILAC=Color("#c1adff")

static func label(parent:Control,value:String,px:int,color:Color,bold:=false)->Label:
	var l:=Label.new()
	l.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	l.text=value
	l.add_theme_font_override("font",OverlayText.overlay_font(bold))
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

static func _portrait(card:Control,c:Dictionary,p:Dictionary)->void:
	var head:=Control.new()
	head.custom_minimum_size.y=158
	card.add_child(head)
	var photo:=Art.view(Art.account_avatar(c,p.id),Vector2(158,158))
	photo.name="Portrait"
	head.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE,Control.PRESET_MODE_MINSIZE)
	var fade:=GradientTexture2D.new()
	fade.gradient=Gradient.new()
	fade.gradient.offsets=PackedFloat32Array([0.0,0.54,0.78,1.0])
	fade.gradient.colors=PackedColorArray([Color("#293153"),Color("#202c45"),Color("#17233418"),Color("#17233400")])
	var veil:=TextureRect.new()
	veil.texture=fade
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	head.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info:=Desk.v(head,7)
	info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info.offset_left=21
	info.offset_right=-146
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	var nick:=label(info,p.name,26,Desk.TEXT,true)
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.clip_text=true
	nick.mouse_filter=Control.MOUSE_FILTER_PASS
	nick.tooltip_text=p.name
	label(info,ROLES.get(p.role,"Без роли"),17,LILAC,true)
	var line:=Desk.h(info,9)
	line.add_child(Levels.make(p.elo,true,43))
	label(line,"%d ELO"%p.elo,21,Desk.TEXT,true).name="Elo"

static func _metric(grid:Control,caption:String,value:String,hint:String,accent:bool=false)->void:
	var cell:=Desk.v(grid,2)
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.mouse_filter=Control.MOUSE_FILTER_PASS
	cell.tooltip_text=hint
	label(cell,caption,15,Desk.DIM,true)
	label(cell,value,26,LILAC if accent else Desk.TEXT,true).name="Value"

static func _form(body:Control,profile:Dictionary,stats:Dictionary)->void:
	var row:=Desk.h(body,5)
	row.custom_minimum_size.y=30
	var title:=label(row,"Форма",16,Desk.DIM)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var history:Array=profile.get("history",[]) if profile.get("history") is Array else []
	var last:=history.slice(maxi(0,history.size()-5))
	if stats.count!=stats.sample_size or last.is_empty() or not last.all(func(m):return m is Dictionary and m.get("won") is bool):
		label(row,"—",18,Desk.DIM)
		return
	for i in last.size():
		var won:bool=last[i].won
		var tint:=Desk.MINT if won else Color("#ff8e97")
		var chip:=label(row,"В" if won else "П",15,tint,true)
		chip.add_theme_stylebox_override("normal",Desk.box(BASE.lerp(tint,.13),BASE.lerp(tint,.29),0,0,6))
		chip.custom_minimum_size.x=30
		chip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		chip.mouse_filter=Control.MOUSE_FILTER_PASS
		chip.tooltip_text=("Последний матч · " if i==last.size()-1 else "")+("Победа" if won else "Поражение")

static func build(parent:Control,c:Dictionary,p:Dictionary,index:int)->Button:
	var profile:=Accounts.owner(c,p.id) if not c.is_empty() else {}
	var stats:=Recent.stats(profile)
	var shell:=PanelContainer.new()
	shell.name="Candidate%d"%index
	shell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	shell.add_theme_stylebox_override("panel",Desk.box(BASE,Color("#384768"),1,1,16))
	shell.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	parent.add_child(shell)
	var card:=Desk.v(shell,0)
	_portrait(card,c,p)
	var pad:=MarginContainer.new()
	for edge in ["top","bottom","left","right"]: pad.add_theme_constant_override("margin_"+edge,20)
	card.add_child(pad)
	var body:=Desk.v(pad,16)
	var count:=int(stats.count)
	var header:=Desk.h(body)
	var sample:=label(header,"FACEIT   /   "+("20 МАТЧЕЙ" if count==20 else ("НЕТ МАТЧЕЙ" if count==0 else "%d ИЗ 20"%count)),15,Desk.DIM,true)
	sample.name="Sample"
	sample.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var h:Array=profile.get("history",[]) if profile.get("history") is Array else []
	var valid_wins:bool=count>0 and count==stats.sample_size and h.slice(maxi(0,h.size()-20)).all(func(m):return m is Dictionary and m.get("won") is bool)
	label(header,"Победы  "+("%.1f%%"%stats.winrate if valid_wins else "—"),16,Desk.MINT,true).name="WinRate"
	var grid:=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",12)
	body.add_child(grid)
	_metric(grid,"AVG","%.1f"%stats.avg_kills if count else "—","Среднее число убийств за матч",true)
	_metric(grid,"K/D","%.2f"%stats.kd if stats.kd_available else "—","Убийства за одну смерть")
	_metric(grid,"ADR","%.1f"%stats.adr if stats.adr>=0 else "—","Средний урон за раунд")
	_metric(grid,"K/R","%.2f"%stats.kr if stats.kr_available else "—","Убийства за раунд")
	_metric(grid,"Рейтинг","%.2f"%stats.rating if stats.rating>=0 else "—","Средний рейтинг за матч")
	_metric(grid,"Всего игр",str(int(profile.matches)) if int(profile.get("matches",-1))>=count else "—","Всего матчей FACEIT за карьеру")
	var track:=ProgressBar.new()
	track.min_value=0
	track.max_value=100
	track.value=stats.winrate if valid_wins else 0.0
	track.show_percentage=false
	track.custom_minimum_size.y=5
	track.add_theme_stylebox_override("background",Desk.box(Color("#364458"),Color.TRANSPARENT,0,0,2))
	track.add_theme_stylebox_override("fill",Desk.box(Desk.MINT,Color.TRANSPARENT,0,0,2))
	track.tooltip_text="Доля побед за последние матчи" if valid_wins else "Нет данных о победах"
	body.add_child(track)
	body.move_child(track,1)
	var line:=ColorRect.new()
	line.color=Desk.LINE
	line.custom_minimum_size.y=1
	body.add_child(line)
	_form(body,profile,stats)
	var button:=Button.new()
	button.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	button.name="CoverCandidate%d"%index
	button.text="Взять на серию"
	button.accessibility_name="Взять на серию · "+str(p.name)
	button.custom_minimum_size.y=50
	button.add_theme_font_override("font",OverlayText.overlay_font(true))
	button.add_theme_font_size_override("font_size",18)
	button.add_theme_color_override("font_color",LILAC)
	button.add_theme_color_override("font_hover_color",Desk.BG)
	button.add_theme_color_override("font_pressed_color",Desk.BG)
	button.add_theme_stylebox_override("normal",Desk.box(Color("#2a2845"),Color("#655990"),10,7,9))
	button.add_theme_stylebox_override("hover",Desk.box(LILAC,LILAC,10,7,9))
	button.add_theme_stylebox_override("pressed",Desk.box(Desk.ACCENT,Desk.ACCENT,10,7,9))
	button.add_theme_stylebox_override("focus",Desk.box(Color.TRANSPARENT,LILAC,10,7,9))
	body.add_child(button)
	return button
