extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
# Calendar-month settled cash flows. A future month is not a zero month.
const INCOME:=Color("#83d3a3")
const SPEND:=Color("#eab875")
const GRID:=Color("#343a48")
const DIM:=Color("#a6adbb")
var months: Array=[]
var through:=12
var ru:=true

static func scale_for(rows: Array) -> int:
	var maximum:=1
	for row in rows:
		maximum=maxi(maximum,maxi(int(row.get("earned",0)),int(row.get("spent",0))))
	var unit:=pow(10.0,maxf(0.0,floorf(log(float(maximum))/log(10.0))-1.0))
	return maxi(4,ceili(float(maximum)/(4.0*unit))*roundi(4.0*unit))

func setup(rows: Array,through_month: int,language: String) -> void:
	name="DarknetFinanceChart"
	months=rows.duplicate(true)
	through=clampi(through_month,0,12)
	ru=language=="ru"
	custom_minimum_size.y=190
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	if months.size()!=12 or size.x<220: return
	var font:=get_theme_default_font()
	var plot:=Rect2(Vector2(88,16),Vector2(size.x-101,size.y-48))
	var top:=scale_for(months.slice(0,through))
	for tick in range(5):
		var y:=plot.end.y-plot.size.y*float(tick)/4.0
		draw_line(Vector2(plot.position.x,y),Vector2(plot.end.x,y),GRID,1)
		draw_string(font,Vector2(2,y+4),"$"+str(roundi(float(top)*tick/4.0)),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,DIM)
	var step:=plot.size.x/12.0
	var bar:=maxf(2.0,minf(22.0,step*0.32))
	var names:=["Я","Ф","М","А","М","И","И","А","С","О","Н","Д"] if ru else ["J","F","M","A","M","J","J","A","S","O","N","D"]
	for i in range(12):
		var x:=plot.position.x+step*(i+0.5)
		if i<through:
			var row: Dictionary=months[i]
			for series in range(2):
				var value:=maxi(0,int(row.get("earned" if series==0 else "spent",0)))
				var height:=plot.size.y*float(value)/top
				if value>0: draw_rect(Rect2(Vector2(x-bar-1.0 if series==0 else x+1.0,plot.end.y-height),Vector2(bar,height)),INCOME if series==0 else SPEND)
		else:
			draw_rect(Rect2(Vector2(x-step*0.38,plot.position.y),Vector2(step*0.76,plot.size.y)),Color("#20232b"))
		var label:=str(names[i])
		draw_string(font,Vector2(x-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x*0.5,size.y-7),label,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,DIM)
