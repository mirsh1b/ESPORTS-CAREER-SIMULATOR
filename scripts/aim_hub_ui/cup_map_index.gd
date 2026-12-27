extends Control
# A playable minimap of the whole real draw: click/drag a lane to show it,
# or use Home/End and arrow keys. Selection never advances the career clock.
signal branch_requested(stage:int,branch:int)
const Kit=preload("res://scripts/aim_hub_ui/kit.gd")
var stages:Array=[]
var stage:=0
var branch:=0
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	focus_mode=Control.FOCUS_ALL
	accessibility_name="Обзор турнирной сетки"
	tooltip_text="Нажми на этап и ветку. Стрелки переключают ветку и этап."
	resized.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
func field()->Rect2:return Rect2(4,6,maxf(1.,size.x-8),maxf(1.,size.y-12))
func _draw()->void:
	if stages.is_empty():return
	var f:=field()
	var pitch:=f.size.x/stages.size()
	for s in range(stages.size()):
		var amount:int=stages[s].size()
		for i in range(amount):
			var pair:Dictionary=stages[s][i]
			var y:=f.position.y+(i+.5)*f.size.y/amount
			var x:=f.position.x+s*pitch
			var tone:=Kit.LINE.lightened(.22) if str(pair.get("winner","")).is_empty() else Color(Kit.MUTED,.7)
			draw_line(Vector2(x,y),Vector2(x+pitch*.45,y),tone,1.)
			if s+1<stages.size():
				var next_y:float=f.position.y+((i>>1)+.5)*f.size.y/stages[s+1].size()
				draw_polyline(PackedVector2Array([Vector2(x+pitch*.45,y),Vector2(x+pitch*.61,y),Vector2(x+pitch*.61,next_y),Vector2(x+pitch,next_y)]),tone,.8,true)
	var count:=maxi(1,ceili(stages[stage].size()/4.0))
	var rect:=Rect2(f.position+Vector2(stage*pitch,branch*f.size.y/count),Vector2(mini(3,stages.size()-stage)*pitch,f.size.y/count))
	draw_rect(rect,Color(Kit.ORANGE,.13));draw_rect(rect,Kit.ORANGE,false,1.4)
	if has_focus():draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),Kit.ORANGE,false,1.8)
func _gui_input(event:InputEvent)->void:
	if stages.is_empty():return
	if event is InputEventKey and event.pressed and not event.echo:
		var s:=stage;var b:=branch
		match event.keycode:
			KEY_LEFT:s-=1;b=0
			KEY_RIGHT:s+=1;b=0
			KEY_UP:b-=1
			KEY_DOWN:b+=1
			KEY_HOME:b=0
			KEY_END:b=100
			_:return
		s=clampi(s,0,stages.size()-1);branch_requested.emit(s,clampi(b,0,ceili(stages[s].size()/4.)-1));accept_event();return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:grab_focus()
	elif not (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):return
	var f:=field();var xy:Vector2=((event.position-f.position)/f.size).clamp(Vector2.ZERO,Vector2(.9999,.9999))
	var s:=clampi(floori(xy.x*stages.size()),0,stages.size()-1)
	branch_requested.emit(s,floori(xy.y*ceili(stages[s].size()/4.)));accept_event()
