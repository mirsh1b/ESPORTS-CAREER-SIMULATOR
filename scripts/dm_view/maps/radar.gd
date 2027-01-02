extends RefCounted

## North-up copy of the stage's immutable floor plan. One small texture
## per map, not a viewport: no actor, camera, receipt or line of sight data.
const Layout = preload("res://scripts/dm_view/layout.gd")
const PX := 4.0
const FLOOR := Color("#24534e")
const WALL := Color("#4c7771")
const LOW := Color("#617b75")
const HIGH := Color("#8ba49a")

class Chart:
	var bounds: Rect2
	var image: Texture2D

static var _charts := {}

static func draw(canvas: CanvasItem,plan: Layout,field: Rect2,origin: Vector2,rate: float) -> void:
	var record: Chart = _charts.get(plan.map_id)
	if not record:
		record = _make(plan)
		_charts[plan.map_id] = record
	var half := field.size/(2.0*rate)
	var seen := record.bounds.intersection(Rect2(origin-half,half*2.0))
	if not seen.has_area(): return
	var at := field.get_center()+(seen.position-origin)*rate
	var px := Layout.Atlas.SCALE if plan.atlas else PX
	var source := Rect2((seen.position-record.bounds.position)*px,seen.size*px)
	canvas.draw_texture_rect_region(record.image,Rect2(at,seen.size*rate),source)

static func _make(plan: Layout) -> Chart:
	if plan.atlas:
		var baked := Chart.new()
		var extent := Layout.Atlas.SIZE
		baked.bounds = Rect2(-51.2,-51.2,102.4,102.4)
		var image := Image.create_empty(extent,extent,false,Image.FORMAT_RGBA8)
		for i in extent*extent:
			var radius := maxi(plan.atlas.space[2*i],plan.atlas.space[2*i+1])
			if radius == 0: continue
			var color := WALL if radius < 30 else FLOOR
			if plan.atlas.space[2*i+1] > 0: color = LOW
			image.set_pixel(i%extent,i/extent,color)
		baked.image = ImageTexture.create_from_image(image)
		return baked
	# Leave a pixel beyond the outer walls so the crop has a clean edge.
	var bounds: Rect2 = plan.floors.front()
	for floor: Rect2 in plan.floors: bounds = bounds.merge(floor)
	for obstacle: Rect2 in plan.cover: bounds = bounds.merge(obstacle)
	bounds = bounds.grow(0.65)
	var count := Vector2i(ceili(bounds.size.x*PX),ceili(bounds.size.y*PX))
	bounds.size = Vector2(count)/PX
	var mask := Image.create_empty(count.x,count.y,false,Image.FORMAT_RGBA8)
	mask.fill(Color.TRANSPARENT)
	for floor: Rect2 in plan.floors: _paint(mask,bounds.position,floor,FLOOR)
	for shell: Dictionary in plan.walls:
		var a: Vector2 = shell.a
		var b: Vector2 = shell.b
		_paint(mask,bounds.position,Rect2(a,b-a).abs().grow(0.115),WALL)
	# The same actual cover as the route search. Not just a cargo icon:
	# doors, columns and different footprints appear at their real size.
	for obstacle: Rect2 in plan.cover: _paint(mask,bounds.position,obstacle,LOW)
	for obstacle: Rect2 in plan.high_cover: _paint(mask,bounds.position,obstacle,HIGH)
	var record := Chart.new()
	record.bounds = bounds
	record.image = ImageTexture.create_from_image(mask)
	return record

static func _paint(mask: Image,origin: Vector2,area: Rect2,tone: Color) -> void:
	var start := (area.position-origin)*PX
	var finish := (area.end-origin)*PX
	var lower := Vector2i(floori(start.x),floori(start.y))
	var upper := Vector2i(ceili(finish.x),ceili(finish.y))
	var ink := Rect2i(lower,upper-lower).intersection(Rect2i(Vector2i.ZERO,mask.get_size()))
	if ink.has_area(): mask.fill_rect(ink,tone)
