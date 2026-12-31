extends Control

## Presentation groups only. OVR still averages all ten attributes equally.
const Profile = preload("res://scripts/my_career/profile.gd")
const UI = preload("res://scripts/my_career/kit.gd")
const HLTV = preload("res://scripts/hltv_teams/kit.gd")
const GROUPS := [
	{"name":"Механика","color":Color("#79b5a7"),"skills":[0,1,2,3,4]},
	{"name":"Тактика","color":Color("#86abcf"),"skills":[5,6,9]},
	{"name":"Команда","color":Color("#cba87c"),"skills":[7,8]}
]
const CENTER_Y:=169.0
const RADIUS:=115.0
const SERIES:=Color("#9fc4e5")
const GRID:=Color("#35465d")
const FIRST_ROW_Y:=84
const ROW_STEP:=47
const CAPTION_X:=[-98,0,98]
# Spokes are built top to bottom on both sides. Traverse the right side in reverse.
const OUTLINE:=[0,1,2,3,4,9,8,7,6,5]
var axes:=PackedVector2Array()
var values:Array=[]
var groups:Array[int]=[]
var skill_rows:Array[Button]=[]
var active_skill:=-1
var scores:Array=[]
var highlighted:=-1
var pinned:=-1
var rows:Array=[[],[],[]]
var captions:Array[Button]=[]

static func averages(attrs:Dictionary) -> Array:
	var keys:=Profile.Attributes.MECHANICS+Profile.Attributes.MENTAL
	var results:Array=[]
	for group in GROUPS:
		var sum:=0.0
		var known:=true
		for i in group.skills:
			var value:Variant=attrs.get(keys[i])
			if value is int or value is float: sum+=value
			else: known=false
		results.append(sum/group.skills.size() if known else null)
	return results

func build(page:UI,panel:Panel,attrs:Dictionary,skills:Array) -> void:
	name="SkillRadar"
	mouse_filter=MOUSE_FILTER_IGNORE
	panel.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scores=averages(attrs)
	var middle:=panel.size.x*0.5
	var column:=middle-232
	var keys:=Profile.Attributes.MECHANICS+Profile.Attributes.MENTAL
	var slots:=[0,0]
	for i in GROUPS.size():
		var group:Dictionary=GROUPS[i]
		var side:=0 if i==0 else 1
		var x:=28.0 if side==0 else panel.size.x-column-28
		var names:Array[String]=[]
		for j in group.skills:
			var item:Array=skills[j]
			names.append(item[0].to_lower())
			var slot:int=slots[side]
			var index:=axes.size()
			var direction:=Vector2.from_angle((slot-2)*TAU/10)
			if side==0: direction.x*=-1
			axes.append(direction*RADIUS)
			groups.append(i)
			var raw:Variant=attrs.get(keys[j])
			var known:=raw is float or raw is int
			var ratio:=clampf(float(raw)/100.0,0.0,1.0) if known else 0.0
			values.append(ratio if known else null)
			var row:=page.metric(self,item,x,FIRST_ROW_Y+slot*ROW_STEP-16,column,ROW_STEP)
			_bind(row,i,index)
			skill_rows.append(row)
			rows[i].append(row)
			var label:=page.txt(row,item[0],0 if side==0 else 45,0,column-45,31,19,HLTV.INK,false,HORIZONTAL_ALIGNMENT_LEFT if side==0 else UI.END)
			UI.K.fit(label,label.size.x-6,19,15)
			page.txt(row,item[1],column-45 if side==0 else 0,0,45,31,21,HLTV.WHITE,true,UI.END if side==0 else HORIZONTAL_ALIGNMENT_LEFT)
			row.add_theme_stylebox_override("hover",UI.K.skin(UI.CLEAR))
			row.draw.connect(_scale.bind(row,ratio,group.color))
			if known:
				var offset:=axes[index]*ratio
				var at:=Vector2(middle,CENTER_Y)+offset
				# Keep hit areas distinct where the axes converge on a rookie profile.
				var half:=clampi(roundi(offset.length()*0.22),5,12)
				var hit:=page.metric(self,item,at.x-half,at.y-half,2*half,2*half)
				hit.name="Vertex%d"%index
				hit.focus_mode=FOCUS_NONE
				hit.add_theme_stylebox_override("hover",UI.K.skin(UI.CLEAR))
				_bind(hit,i,index,true)
			slots[side]+=1
		var text:=Profile.R.fmt(scores[i],1)
		var description:="В расчёт входят "+", ".join(names.slice(0,-1))+" и "+names[-1]+". Балл — их среднее."
		if scores[i]==null: description="Для расчёта нужны все навыки группы. Учитываются "+", ".join(names)+"."
		var axis:=[group.name,text,description+" Клик закрепляет подсветку, повторный снимает."]
		var center:float=middle+CAPTION_X[i]
		var caption:=page.metric(self,axis,center-93,6 if i==1 else 290,186,42)
		caption.name="Axis%d"%i
		captions.append(caption)
		_bind(caption,i,-1,true)
		var color:Color=group.color
		caption.add_theme_stylebox_override("hover",HLTV.skin(Color(color,0.10),UI.CLEAR,3))
		caption.add_theme_stylebox_override("focus",HLTV.skin(UI.CLEAR,color,3))
		page.box(caption,12,12,3,18,color,UI.CLEAR,0)
		var title:=page.txt(caption,group.name,25,0,98,42,18,HLTV.INK)
		UI.K.fit(title,98,18,15)
		var value:=page.txt(caption,text,124,0,50,42,21,HLTV.WHITE,true,UI.END)
		UI.K.fit(value,50,21,16)

func _scale(row:Button,ratio:float,color:Color) -> void:
	var w:=row.size.x
	row.draw_rect(Rect2(0,34,w,3),Color("#2b3b50"))
	if ratio>0:
		row.draw_rect(Rect2(0,34,w*ratio,3),color)

func _bind(button:Button,index:int,skill:int,axis:bool=false) -> void:
	button.set_meta("skill_hint",true)
	button.mouse_entered.connect(_highlight.bind(index,skill))
	button.focus_entered.connect(_highlight.bind(index,skill))
	button.mouse_exited.connect(_highlight.bind(-1))
	button.focus_exited.connect(_highlight.bind(-1))
	if axis:
		button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		button.pressed.connect(_pin.bind(index))

func _pin(index:int) -> void:
	pinned=-1 if pinned==index else index
	for i in captions.size():
		var color:Color=GROUPS[i].color
		var skin:=HLTV.skin(Color(color,0.13),Color(color,0.55),3) if i==pinned else HLTV.skin(UI.CLEAR)
		captions[i].add_theme_stylebox_override("normal",skin)
	_highlight(-1)

func _highlight(index:int,skill:int=-1) -> void:
	highlighted=pinned if index==-1 else index
	active_skill=skill
	for i in skill_rows.size():
		var selected:=i==active_skill if active_skill>=0 else highlighted in [-1,groups[i]]
		skill_rows[i].modulate.a=1.0 if selected else 0.60
	queue_redraw()

func _accent(i:int) -> Color:
	return GROUPS[groups[i]].color

func _selected(i:int) -> bool:
	return active_skill==i if active_skill>=0 else highlighted==groups[i]

func _draw() -> void:
	if axes.is_empty(): return
	draw_set_transform(Vector2(size.x/2,CENTER_Y))
	_grid()
	# Leave gaps for missing skills instead of plotting a zero in their place.
	for k in OUTLINE.size():
		var i:int=OUTLINE[k-1]
		var j:int=OUTLINE[k]
		if values[i]==null or values[j]==null: continue
		var a:=axes[i]*float(values[i])
		var b:=axes[j]*float(values[j])
		if absf(a.cross(b))>0.01:
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO,a,b]),Color(SERIES,0.17))
		if a.distance_squared_to(b)>0.01:
			draw_line(a,b,SERIES,2.1,true)
	for i in axes.size():
		if values[i]==null: continue
		var p:=axes[i]*float(values[i])
		var selected:=_selected(i)
		var radius:=4.5 if selected else 3.2
		draw_circle(p,radius+1.2,HLTV.DARK,true,-1,true)
		draw_circle(p,radius,_accent(i) if selected else SERIES,true,-1,true)

func _grid() -> void:
	for level in range(1,5):
		var ring:=PackedVector2Array()
		for i in OUTLINE: ring.append(axes[i]*(level/4.0))
		ring.append(ring[0])
		draw_polyline(ring,Color("#4d6279") if level==4 else GRID,1.0,true)
	for i in axes.size():
		var dir:=axes[i]
		var unit:=dir.normalized()
		var color:=_accent(i)
		var selected:=_selected(i)
		draw_line(Vector2.ZERO,dir,color if selected else GRID,1.5 if selected else 1.0,true)
		# The outer arc identifies the group even when a score is close to zero.
		var angle:=dir.angle()
		var span:=PI/axes.size()-0.026
		draw_arc(Vector2.ZERO,RADIUS+5,angle-span,angle+span,24,Color(color,1.0 if selected else 0.65),3.0 if selected else 2.0,true)
		if selected:
			var start:=Vector2(signf(dir.x)*190,FIRST_ROW_Y+(i%5)*ROW_STEP-CENTER_Y)
			draw_line(start,dir+unit*10,color,1.5,true)
