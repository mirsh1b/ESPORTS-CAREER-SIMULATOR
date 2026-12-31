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
const ORIGIN := Vector2(0,170)
const AXES := [Vector2(-126,50),Vector2(0,-100),Vector2(126,50)]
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
	name="SkillTriangle"
	mouse_filter=MOUSE_FILTER_IGNORE
	panel.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scores=averages(attrs)
	var middle:=panel.size.x*0.5
	var column:=middle-232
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
			var row:=page.metric(self,item,x,66+slot*51,column,51)
			_bind(row,i)
			rows[i].append(row)
			var label:=page.txt(row,item[0],0,0,column-45,31,19,HLTV.INK)
			UI.K.fit(label,label.size.x-6,19,15)
			page.txt(row,item[1],column-45,0,45,31,22,group.color,true,UI.END)
			var ratio:=clampf(float(item[1])/100.0,0.0,1.0) if item[1]!=Profile.R.EMPTY else 0.0
			row.draw.connect(_scale.bind(row,ratio,group.color))
			slots[side]+=1
		var text:=Profile.R.fmt(scores[i],1)
		var description:="В расчёт входят "+", ".join(names.slice(0,-1))+" и "+names[-1]+". Балл — их среднее."
		if scores[i]==null: description="Для расчёта нужны все навыки группы. Учитываются "+", ".join(names)+"."
		var axis:=[group.name,text,description+" Клик закрепляет подсветку, повторный снимает."]
		var center:float=middle+AXES[i].x*0.78
		var caption:=page.metric(self,axis,center-93,14 if i==1 else 281,186,43)
		caption.name="Axis%d"%i
		captions.append(caption)
		_bind(caption,i,true)
		var color:Color=group.color
		caption.add_theme_stylebox_override("normal",HLTV.skin(HLTV.HIGH,HLTV.LINE,6))
		caption.add_theme_stylebox_override("hover",HLTV.skin(HLTV.HIGH.lightened(0.06),color,6))
		caption.add_theme_stylebox_override("focus",HLTV.skin(UI.CLEAR,color,6,2))
		HLTV.icon(caption,group.icon,7,11,21,color)
		var title:=page.txt(caption,group.name,33,0,96,43,17,HLTV.WHITE,true)
		UI.K.fit(title,94,17,15)
		var value:=page.txt(caption,text,129,0,50,43,22,color,true,UI.END)
		UI.K.fit(value,50,22,16)
		if scores[i]!=null:
			var at:=Vector2(middle,0)+_point(i)
			var hit:=page.metric(self,axis,at.x-13,at.y-13,26,26)
			hit.name="Vertex%d"%i
			hit.focus_mode=FOCUS_NONE
			hit.add_theme_stylebox_override("hover",UI.K.skin(UI.CLEAR))
			_bind(hit,i,true)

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

func _bind(button:Button,index:int,axis:bool=false) -> void:
	button.set_meta("skill_hint",true)
	button.mouse_entered.connect(_highlight.bind(index))
	button.focus_entered.connect(_highlight.bind(index))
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

func _highlight(index:int) -> void:
	highlighted=pinned if index==-1 else index
	for i in rows.size():
		for row in rows[i]: row.modulate.a=1.0 if highlighted in [-1,i] else 0.53
	queue_redraw()

func _point(i:int) -> Vector2:
	return ORIGIN+AXES[i]*clampf(float(scores[i])/100.0,0.0,1.0)

func _draw() -> void:
	if scores.is_empty(): return
	draw_set_transform(Vector2(size.x/2,0)+ORIGIN)
	_grid()
	if not scores.has(null):
		var points:=PackedVector2Array()
		var colors:=PackedColorArray()
		for i in 3:
			points.append(_point(i)-ORIGIN)
			colors.append(GROUPS[i].color)
		if absf((points[1]-points[0]).cross(points[2]-points[0]))>0.01:
			var fill:=PackedColorArray()
			for i in 3: fill.append(Color(colors[i],0.72 if highlighted==i else 0.41))
			draw_polygon(points,fill)
		points.append(points[0])
		colors.append(colors[0])
		draw_polyline(points,Color("#081728a0"),7,true)
		draw_polyline_colors(points,colors,3.5,true)
	for i in 3:
		if scores[i]==null: continue
		var color:Color=GROUPS[i].color
		var p:=_point(i)-ORIGIN
		var r:=9 if highlighted==i else 7
		draw_circle(p,r+6,Color(color,0.2),true,-1,true)
		draw_circle(p,r+2,HLTV.DARK,true,-1,true)
		draw_circle(p,r,color,true,-1,true)
		draw_circle(p,r-3,HLTV.WHITE,true,-1,true)

func _grid() -> void:
	# The three short spokes are grid guides, not additional attributes.
	var outline:=PackedVector2Array([AXES[1],-AXES[0],AXES[2],-AXES[1],AXES[0],-AXES[2],AXES[1]])
	for level in range(5,0,-1):
		var ring:=PackedVector2Array()
		for dir in outline: ring.append(dir*(level/5.0))
		draw_colored_polygon(ring.slice(0,6),Color("#14253b") if level%2 else Color("#102034"))
		draw_polyline(ring,Color("#405b7b") if level==5 else Color("#29405c"),1.4,true)
	for i in 3:
		var color:Color=GROUPS[i].color
		var dir:Vector2=AXES[i]
		draw_dashed_line(Vector2.ZERO,-dir,Color("#3b526e"),1,4)
		draw_line(Vector2.ZERO,dir,Color(color,0.8 if highlighted==i else 0.47),1.6,true)
		for edge in [2*i,2*i+1]:
			var start:=outline[edge]
			var step:=outline[edge+1]-start
			var normal:=Vector2(step.y,-step.x).normalized()
			for n in range(1,10):
				var at:=start+step*(n/10.0)+normal*3
				draw_line(at,at+normal*(5 if n==5 else 2),Color("#526987"),1.2,true)
		draw_circle(dir,3,color,true,-1,true)
	draw_circle(Vector2.ZERO,2.5,HLTV.INK,true,-1,true)
