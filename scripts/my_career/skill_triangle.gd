extends Control

## Presentation groups only. OVR still averages all ten attributes equally.
const Profile = preload("res://scripts/my_career/profile.gd")
const UI = preload("res://scripts/my_career/kit.gd")
const GROUPS := [
	{"name":"Механика","color":UI.A,"skills":[0,1,2,3,4]},
	{"name":"Тактика","color":UI.BLUE,"skills":[5,6,9]},
	{"name":"Команда","color":Color("#bf9aff"),"skills":[7,8]}
]
const ORIGIN := Vector2(0,200)
const AXES := [Vector2(-126,63),Vector2(0,-126),Vector2(126,63)]
var scores:Array=[]
var highlighted:=-1
var rows:Array=[[],[],[]]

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
	var column:=middle-220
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
			var row:=page.metric(self,item,x,71+slot*48,column,48)
			_bind(row,i)
			rows[i].append(row)
			if slot>0: page.box(row,0,0,column,1,UI.LINE,UI.CLEAR,0)
			page.box(row,0,20,8,8,group.color,UI.CLEAR,4)
			var value_width:=46 if item[1].length()>=3 else 34
			var label:=page.txt(row,item[0],18,0,column-value_width-20,48,20)
			UI.K.fit(label,label.size.x-5,20,15)
			page.txt(row,item[1],column-value_width,0,value_width,48,22,group.color,true,UI.END)
			slots[side]+=1
		var text:=Profile.R.fmt(scores[i],1)
		var description:="Среднее значение навыков по шкале от 0 до 100. В расчёт входят "+", ".join(names.slice(0,-1))+" и "+names[-1]+"."
		if scores[i]==null: description="Для расчёта нужны все навыки группы. Учитываются "+", ".join(names)+"."
		var axis:=[group.name,text,description]
		var center:float=middle+AXES[i].x*0.72
		var caption:=page.metric(self,axis,center-86,21 if i==1 else 274,172,42)
		caption.name="Axis%d"%i
		_bind(caption,i)
		var width:=UI.K.BOLD.get_string_size(group.name,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+4
		var digits:=UI.K.BOLD.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+3
		var left:=(172-width-6-digits)*0.5
		page.txt(caption,group.name,left,0,width,42,18,UI.INK,true)
		page.txt(caption,text,left+width+6,0,digits,42,24,group.color,true)
		if scores[i]!=null:
			var at:=Vector2(middle,0)+_point(i)
			var hit:=page.metric(self,axis,at.x-13,at.y-13,26,26)
			hit.name="Vertex%d"%i
			hit.focus_mode=FOCUS_NONE
			hit.add_theme_stylebox_override("hover",UI.K.skin(UI.CLEAR))
			_bind(hit,i)

func _bind(button:Button,index:int) -> void:
	button.set_meta("skill_hint",true)
	button.mouse_entered.connect(_highlight.bind(index))
	button.focus_entered.connect(_highlight.bind(index))
	button.mouse_exited.connect(_highlight.bind(-1))
	button.focus_exited.connect(_highlight.bind(-1))

func _highlight(index:int) -> void:
	highlighted=index
	for i in rows.size():
		for row in rows[i]:
			row.modulate.a=1.0 if index in [-1,i] else 0.56
			row.add_theme_stylebox_override("normal",UI.K.skin(Color(GROUPS[i].color,0.08) if index==i else UI.CLEAR))
	queue_redraw()

func _point(i:int) -> Vector2:
	return ORIGIN+AXES[i]*clampf(float(scores[i])/100.0,0.0,1.0)

func _draw() -> void:
	if scores.is_empty(): return
	draw_set_transform(Vector2(size.x/2,0))
	for level in range(1,6):
		var grid:=PackedVector2Array()
		for dir in AXES: grid.append(ORIGIN+dir*(level/5.0))
		grid.append(grid[0])
		draw_polyline(grid,Color("#4c6584") if level==5 else Color("#2c4059"),1.5,true)
	for i in 3:
		var color:Color=GROUPS[i].color
		draw_line(ORIGIN,ORIGIN+AXES[i],Color(color,0.9 if highlighted==i else 0.35),1.5,true)
		draw_circle(ORIGIN+AXES[i],3,Color(color,0.65),true,-1,true)
	if not scores.has(null):
		var points:=PackedVector2Array()
		var colors:=PackedColorArray()
		for i in 3:
			points.append(_point(i))
			colors.append(GROUPS[i].color)
		if absf((points[1]-points[0]).cross(points[2]-points[0]))>0.01:
			var fill:=PackedColorArray()
			for i in 3: fill.append(Color(colors[i],0.52 if highlighted==i else 0.25))
			draw_polygon(points,fill)
		points.append(points[0])
		colors.append(colors[0])
		for width in [13.0,7.0]:
			var glow:=PackedColorArray()
			for color in colors: glow.append(Color(color,0.045 if width>10 else 0.10))
			draw_polyline_colors(points,glow,width,true)
		draw_polyline_colors(points,colors,3.0,true)
	draw_circle(ORIGIN,3,UI.INK,true,-1,true)
	for i in 3:
		if scores[i]==null: continue
		var color:Color=GROUPS[i].color
		var p:=_point(i)
		var r:=8 if highlighted==i else 6
		draw_circle(p,r+5,Color(color,0.17),true,-1,true)
		draw_circle(p,r+2,UI.K.BG,true,-1,true)
		draw_circle(p,r,color,true,-1,true)
		draw_circle(p,r-3,UI.INK,true,-1,true)
