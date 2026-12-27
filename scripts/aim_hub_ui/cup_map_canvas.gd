extends Container

# A window on one real single-elimination subtree. Each child has its
# original round/index coordinates, never a new synthetic seed or result.
const Kit=preload("res://scripts/aim_hub_ui/kit.gd")
const GAP:=56.0
const HEAD:=48.0
const H:=102.0
const PAD:=12.0
var first_stage:=0
var first_pair:=0
var lanes:=1
var lead_count:=4
var rounds:Array=[]
var selected:=""
var winner:=""
var nominal_width:=294.
var desired_height:=520.

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_PASS
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)

func configure(stages:Array,stage:int,start:int)->void:
	rounds=stages;first_stage=stage;first_pair=start
	lanes=mini(3,rounds.size()-stage)
	lead_count=mini(4,rounds[stage].size()-start)
	update_minimum_size();queue_sort();queue_redraw()

func _get_minimum_size()->Vector2:
	return Vector2(PAD*2+nominal_width*lanes+GAP*(lanes-1),maxf(desired_height,HEAD+2*PAD+lead_count*(H+11.)))

func lane_w()->float:
	return (size.x-PAD*2.-(lanes-1)*GAP)/maxi(1,lanes)

func area(stage:int,index:int)->Rect2:
	var lane:=stage-first_stage
	var stride:=1<<lane
	var first:=first_pair>>lane
	var x:=PAD+lane*(lane_w()+GAP)
	var pitch:=(size.y-HEAD-2*PAD)/maxi(1,lead_count)
	var center:=HEAD+PAD+pitch*((index-first+.5)*stride)
	return Rect2(x,center-H*.5,lane_w(),H)

func _notification(what:int)->void:
	if what!=NOTIFICATION_SORT_CHILDREN or rounds.is_empty():return
	for child in get_children():
		if not child is Control:continue
		var stage:=int(child.get_meta("map_stage",first_stage))
		if child.has_meta("map_index"):
			fit_child_in_rect(child,area(stage,int(child.get_meta("map_index"))))
		else:
			var lane:=stage-first_stage
			fit_child_in_rect(child,Rect2(PAD+(lane_w()+GAP)*lane,PAD,lane_w(),HEAD-5.))

func _draw()->void:
	if rounds.is_empty():return
	draw_rect(Rect2(Vector2.ZERO,size),Kit.PANEL.lerp(Kit.ALT,.23))
	for x in range(10,ceili(size.x),25):
		for y in range(14,ceili(size.y),25): draw_circle(Vector2(x,y),.82,Color(Kit.MUTED,.19))
	for lane in range(lanes-1):
		var stage:=first_stage+lane
		var start:=first_pair>>lane
		var count:=maxi(1,lead_count>>lane)
		for index in range(start,mini(rounds[stage].size(),start+count)):
			var pair:Dictionary=rounds[stage][index]
			var source:=area(stage,index)
			var target:=area(stage+1,index>>1)
			var win:=str(pair.get("winner",""))
			var high:=not win.is_empty() and (win==winner or win=="you")
			var origin:=Vector2(source.end.x,source.get_center().y)
			var to:=Vector2(target.position.x,target.position.y+H*(.49 if index%2==0 else .8))
			var elbow:=origin.x+GAP*.50
			var line:=PackedVector2Array([origin,Vector2(elbow,origin.y),Vector2(elbow,to.y),to])
			draw_polyline(line,Kit.GREEN if high else Kit.LINE.lightened(.16),2.6 if high else 1.4,true)
			if high:draw_circle(origin,2.4,Kit.GREEN)
