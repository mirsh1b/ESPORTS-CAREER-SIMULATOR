extends Container

# A window on one real single-elimination subtree. Each child has its
# original round/index coordinates, never a new synthetic seed or result.
const Kit=preload("res://scripts/aim_hub_ui/kit.gd")
const GAP:=56.0
var head_h:=48.0
var card_h:=102.0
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
	return Vector2(PAD*2+nominal_width*lanes+lane_gap()*(lanes-1),maxf(desired_height,head_h+2*PAD+lead_count*(card_h+11.)))

func lane_gap()->float:
	return 120. if lanes==2 else GAP

func lane_w()->float:
	var available:=(size.x-PAD*2.-(lanes-1)*lane_gap())/maxi(1,lanes)
	# Semi-finals and the lone final remain legible cards centered on the
	# canvas, not two stretched tables or a single edge-to-edge stripe.
	if lanes<3:return minf(available,maxf(nominal_width,575. if lanes==1 else 600.))
	return available

func lane_x(lane:int)->float:
	var inner:=lanes*lane_w()+(lanes-1)*lane_gap()
	return (size.x-inner)*.5+lane*(lane_w()+lane_gap())

func area(stage:int,index:int)->Rect2:
	var lane:=stage-first_stage
	var stride:=1<<lane
	var first:=first_pair>>lane
	var x:=lane_x(lane)
	var pitch:=(size.y-head_h-2*PAD)/maxi(1,lead_count)
	var center:=head_h+PAD+pitch*((index-first+.5)*stride)
	return Rect2(x,center-card_h*.5,lane_w(),card_h)

func _notification(what:int)->void:
	if what!=NOTIFICATION_SORT_CHILDREN or rounds.is_empty():return
	for child in get_children():
		if not child is Control:continue
		var stage:=int(child.get_meta("map_stage",first_stage))
		if child.has_meta("map_index"):
			fit_child_in_rect(child,area(stage,int(child.get_meta("map_index"))))
		else:
			var lane:=stage-first_stage
			fit_child_in_rect(child,Rect2(lane_x(lane),PAD,lane_w(),head_h-5.))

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
			var to:=Vector2(target.position.x,target.position.y+card_h*(.49 if index%2==0 else .8))
			var elbow:=origin.x+lane_gap()*.50
			var line:=PackedVector2Array([origin,Vector2(elbow,origin.y),Vector2(elbow,to.y),to])
			draw_polyline(line,Kit.GREEN if high else Kit.LINE.lightened(.16),2.6 if high else 1.4,true)
			if high:draw_circle(origin,2.4,Kit.GREEN)
