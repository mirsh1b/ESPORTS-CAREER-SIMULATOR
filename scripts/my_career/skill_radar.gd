extends Control

## Presentation groups only. OVR still averages all ten attributes equally.
const Profile = preload("res://scripts/my_career/profile.gd")
const UI = preload("res://scripts/my_career/kit.gd")
const HLTV = preload("res://scripts/hltv_teams/kit.gd")
const GROUPS := [
	{"name":"Механика","color":HLTV.GREEN,"icon":"a_rank","skills":[0,1,2,3,4]},
	{"name":"Тактика","color":HLTV.SKY,"icon":"coach","skills":[5,6,9]},
	{"name":"Команда","color":HLTV.GOLD,"icon":"team","skills":[7,8]}
]
const CENTER_Y:=170.0
const RADIUS:=Vector2(115,97)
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
			page.txt(row,item[1],column-45 if side==0 else 0,0,45,31,22,group.color,true,UI.END if side==0 else HORIZONTAL_ALIGNMENT_LEFT)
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
		var caption:=page.metric(self,axis,center-93,14 if i==1 else 281,186,43)
		caption.name="Axis%d"%i
		captions.append(caption)
		_bind(caption,i,-1,true)
		var color:Color=group.color
		caption.add_theme_stylebox_override("normal",HLTV.skin(HLTV.HIGH,HLTV.LINE,6))
		caption.add_theme_stylebox_override("hover",HLTV.skin(HLTV.HIGH.lightened(0.06),color,6))
		caption.add_theme_stylebox_override("focus",HLTV.skin(UI.CLEAR,color,6,2))
		HLTV.icon(caption,group.icon,7,11,21,color)
		var title:=page.txt(caption,group.name,33,0,96,43,17,HLTV.WHITE,true)
		UI.K.fit(title,94,17,15)
		var value:=page.txt(caption,text,129,0,50,43,22,color,true,UI.END)
		UI.K.fit(value,50,22,16)

func _scale(row:Button,ratio:float,color:Color) -> void:
	var w:=row.size.x
	row.draw_rect(Rect2(0,34,w,6),Color("#283b55"))
	if ratio>0:
		var end:=w*ratio
		var points:=PackedVector2Array([Vector2(0,34),Vector2(end,34),Vector2(end,40),Vector2(0,40)])
		var base:=color.lerp(HLTV.HIGH,0.36)
		row.draw_polygon(points,PackedColorArray([base,color,color,base]))
	for n in range(1,10):
		row.draw_rect(Rect2(roundf(w*n/10),34,2,6),HLTV.CARD)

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
		var skin:=HLTV.skin(Color(color,0.17),color,6) if i==pinned else HLTV.skin(HLTV.HIGH,HLTV.LINE,6)
		captions[i].add_theme_stylebox_override("normal",skin)
	_highlight(-1)

func _highlight(index:int,skill:int=-1) -> void:
	highlighted=pinned if index==-1 else index
	active_skill=skill
	for i in skill_rows.size():
		var selected:=i==active_skill if active_skill>=0 else highlighted in [-1,groups[i]]
		skill_rows[i].modulate.a=1.0 if selected else 0.53
	queue_redraw()

func _accent(i:int) -> Color:
	return GROUPS[groups[i]].color

func _selected(i:int) -> bool:
	return active_skill==i if active_skill>=0 else highlighted==groups[i]

func _draw() -> void:
	if axes.is_empty(): return
	draw_set_transform(Vector2(size.x/2,CENTER_Y))
	_grid()
	# Adjacent sectors remain readable if a legacy profile lacks one skill.
	for k in OUTLINE.size():
		var i:int=OUTLINE[k-1]
		var j:int=OUTLINE[k]
		if values[i]==null or values[j]==null: continue
		var a:=axes[i]*float(values[i])
		var b:=axes[j]*float(values[j])
		var c1:=_accent(i)
		var c2:=_accent(j)
		if absf(a.cross(b))>0.01:
			var fill:=PackedColorArray([Color("#203f6044"),Color(c1,0.64 if _selected(i) else 0.4),Color(c2,0.64 if _selected(j) else 0.4)])
			draw_polygon(PackedVector2Array([Vector2.ZERO,a,b]),fill)
		if a.distance_squared_to(b)>0.01:
			draw_line(a,b,HLTV.DARK,6,true)
			draw_polyline_colors(PackedVector2Array([a,b]),PackedColorArray([c1,c2]),3,true)
	for i in axes.size():
		if values[i]==null: continue
		var p:=axes[i]*float(values[i])
		var color:=_accent(i)
		var radius:=7.0 if _selected(i) else 5.0
		draw_circle(p,radius+4,Color(color,0.23),true,-1,true)
		draw_circle(p,radius+1.8,HLTV.DARK,true,-1,true)
		draw_circle(p,radius,color,true,-1,true)
		draw_circle(p,radius-2.6,HLTV.WHITE,true,-1,true)

func _grid() -> void:
	for level in range(5,0,-1):
		var ring:=PackedVector2Array()
		for i in OUTLINE: ring.append(axes[i]*(level/5.0))
		draw_colored_polygon(ring,Color("#14253b") if level%2 else Color("#102034"))
		ring.append(ring[0])
		draw_polyline(ring,Color("#45617e") if level==5 else Color("#304762"),1.25,true)
	for i in axes.size():
		var color:=_accent(i)
		var selected:=_selected(i)
		var dir:=axes[i]
		var side:=signf(dir.x)
		var y:float=FIRST_ROW_Y+(i%5)*ROW_STEP-CENTER_Y
		var start:=Vector2(side*190,y)
		var elbow:=Vector2(dir.x+side*(absf(y-dir.y)+14),y)
		var link:=PackedVector2Array([start,elbow,Vector2(dir.x+side*14,dir.y),dir])
		var ink:=Color(color,0.95 if selected else 0.44)
		draw_polyline(link,ink,2.2 if selected else 1.3,true)
		draw_circle(start,3 if selected else 2,ink,true,-1,true)
		draw_line(Vector2.ZERO,dir,ink,2 if selected else 1,true)
	draw_circle(Vector2.ZERO,2.5,HLTV.INK,true,-1,true)
