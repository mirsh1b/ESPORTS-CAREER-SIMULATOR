extends RefCounted
## Purely cinematic, bounded overlay. It sees only the losing player's
## recorded impacts, never the counter-gesture. Nothing enters a save,
## physics world, log, inventory, sound bus or simulation random stream.
const Playback = preload("res://scripts/aim_arena/playback.gd")
enum Setting { FULL, REDUCED, OFF }
const MAX_BURSTS := 5
const MAX_DROPS := 32
const AIR_TIME := 0.242
const FLASH_TIME := 0.133
const WALL_SIZE := Vector2(0.608,0.446)
const DARK := Color("#58080e")
const RED := Color("#9a1016")
const LIGHT := Color("#c52323")
var _contact := PackedVector2Array()
# Sample-independent constants only. Preserve double precision for the sine
# until the final scale multiply; the other two values already were Vector2.
static var _directions := PackedVector2Array()
static var _vertical := PackedFloat64Array()
static var _scatter := PackedVector2Array()
var _round := -1
var _count := 0
var _direction := 1.0
var _enabled := Setting.FULL
static var _mask: ImageTexture
static var _ground: ImageTexture
static var _air: ImageTexture


func _init() -> void:
	_contact.resize(MAX_BURSTS)


static func _static_init() -> void:
	_directions.resize(MAX_DROPS)
	_vertical.resize(MAX_DROPS)
	_scatter.resize(MAX_DROPS)
	for i in MAX_DROPS:
		# A diverging fan with fixed local offsets, not spawned objects.
		var theta := -0.33 + 1.18*sin(2.396*i+0.71)
		var length := 0.46 + 0.66*absf(sin(i*0.842 + 4.27))
		_directions[i] = Vector2.RIGHT.rotated(theta)*length
		_vertical[i] = sin(i*2.55)
		if i%3 != 0:
			_scatter[i] = Vector2(2.7*cos(i*8.01),5.6*sin(i*4.371))


static func _spot(img: Image, center: Vector2, width: float, height: float, shade: float, opacity: float, x_term: PackedFloat64Array) -> void:
	var size := img.get_width()
	var rr := width*width
	var hh := height*height
	var first_x := maxi(0,floori(center.x-width))
	var past_x := mini(ceili(center.x+width)+1,size)
	if first_x >= past_x: return
	# One double-precision column term per brush, not per row. Never
	# approximate the edge, smoothstep or the previous RGBA8 pixel.
	for x in range(first_x,past_x):
		x_term[x] = (x-center.x)*(x-center.x)/rr
	for y in range(maxi(0,floori(center.y-height)),mini(ceili(center.y+height)+1,size)):
		var h := (y-center.y)*(y-center.y)/hh
		if h >= 1.0: continue # d adds a nonnegative term.
		for x in range(first_x,past_x):
			var d := h + x_term[x]
			if d<1.0:
				var a := opacity * (1.0-smoothstep(0.35,1.0,d))
				if a > img.get_pixel(x,y).a:
					img.set_pixel(x,y,Color(shade,shade,shade,a))


static func _hash(i: int) -> float:
	return fposmod(sin(i*12.9898 + 34.733)*43758.5453,1.0)


static func _stamp() -> ImageTexture:
	if _mask:
		return _mask
	# All wall and ground marks share one small irregular paint stencil.
	# Clustered strokes break up the centre. Isolated flecks remain crisp
	# without thousands of remote particles or a frame-by-frame texture.
	var img := Image.create(224,224,false,Image.FORMAT_RGBA8)
	img.fill(Color(1.0,1.0,1.0,0.0))
	var x_term := PackedFloat64Array()
	x_term.resize(img.get_width())
	var middle := Vector2(102,105)
	for i in 58:
		var theta := _hash(5*i+2)*TAU
		var edge := Vector2(cos(theta),sin(theta))
		var start := middle + edge*(4.0+_hash(5*i+3)*17)
		var spray := Vector2(1.35,0.96)*edge
		var reach := 4 + int(_hash(5*i+6)*13)
		var thickness := 1.0 + _hash(5*i+4)*5.5
		var shade := 0.41 + _hash(5*i+5)*0.58
		for j in reach:
			var r := thickness*(1.0-0.72*j/reach)
			var p := start + spray*(j*2.7 + 4.0*_hash(i*9+j))
			_spot(img,p,r*1.24,r,shade,0.82+0.18*_hash(3*i+j),x_term)
	for i in 318:
		var edge := Vector2.RIGHT.rotated(_hash(i*17+2)*TAU)
		var speed := _hash(i*17+7)
		var p := middle + edge*Vector2(1.3,0.93)*(14+90*speed)
		p.y -= 0.21*(p.x-middle.x)
		var radius := 0.72 + (4.4-3.23*speed)*pow(_hash(i*17+8),2.33)
		_spot(img,p,radius*1.16,radius,0.39+_hash(i*17+22)*0.59,0.63+0.37*_hash(i*17+12),x_term)
	# Freeze the short-lived cloud before adding vertical runs to masonry.
	var cloud := img.duplicate() as Image
	cloud.generate_mipmaps()
	_air = ImageTexture.create_from_image(cloud)
	# A flatter stain spreads out across the paving, with no vertical drips.
	for i in 72:
		var theta := _hash(i*28+5)*TAU
		var point := middle + Vector2(cos(theta),sin(theta)*0.82)*_hash(i*37)*37.0
		_spot(cloud,point,8.0+_hash(i+83)*14.0,4.0+_hash(i+1)*9.0,0.44+0.46*_hash(i+81),0.97,x_term)
	cloud.generate_mipmaps()
	_ground = ImageTexture.create_from_image(cloud)
	for i in 9:
		var start := middle + Vector2(82.0*(_hash(3*i+4)-0.44),5.0+30.0*_hash(9*i+1))
		var length := 16+int(_hash(7*i)*46.0)
		var radius := 0.63+0.89*_hash(8*i)
		var tone := _hash(4*i)*0.53+0.37
		for j in length:
			var p := start+Vector2(0.028*j+sin(j*0.31+i)*0.39,j)
			_spot(img,p,radius+(1.15 if j==length-1 else 0.0),2.25,tone,0.80,x_term)
	img.generate_mipmaps()
	_mask = ImageTexture.create_from_image(img)
	return _mask


static func prepare() -> void:
	if not _mask:
		_stamp()


static func stencil(paving: bool) -> ImageTexture:
	prepare()
	return _ground if paving else _mask


static func spread(seed_index: int, age: float) -> float:
	return (0.94 + 0.04*sin(seed_index*4.68)) * smoothstep(0.019, 0.103, age)


static func paving_size(h: float, layer: float, volume: float, age: float) -> Vector2:
	return h*Vector2(0.852+0.11*layer,0.173+0.025*layer)*volume*smoothstep(0.071, 0.171, age)


func reset() -> void:
	_round = -1
	_count = 0


func record(frame: Playback, position: Vector2, value: int) -> void:
	if _round != frame.round_number or frame.landed < _count:
		reset()
		_round = frame.round_number
	_enabled = value
	if _enabled == Setting.OFF or frame.winner not in [0,1]:
		_count = 0
		return
	_direction = 1.0 if (frame.winner == 0) != frame.swapped else -1.0
	while _count < mini(frame.landed, MAX_BURSTS):
		_contact[_count] = position
		_count += 1


func backdrop(ui: Control, frame: Playback) -> void:
	if _enabled != Setting.FULL or _count == 0:
		return
	var alpha := 1.0 - 0.19*smoothstep(0.705, Playback.DURATION, frame.time)
	if alpha <= 0.0:
		return
	var canvas := ui.size
	var h := canvas.y
	var p := _contact[0] * canvas
	var age := frame.time - frame.first - Playback.TRAVEL
	var volume := spread(frame.round_number,age)
	if volume < 0.01:
		return
	var mask := _stamp()
	# Project behind the actors, toward the near masonry. Ground marks
	# stay put after the body moves. Two stamps per plane, no scene nodes.
	var wall := Vector2(canvas.x*(0.5+_direction*(0.411 + 0.011*sin(_round))),clampf(p.y+0.121*h,0.535*h,0.612*h))
	var wall_size := WALL_SIZE * h * volume
	wall_size.x = minf(wall_size.x,1.98*minf(wall.x,canvas.x-wall.x))
	var layer := smoothstep(0.17,0.32,age) + 0.3*float(_count-1)
	ui.draw_texture_rect(mask,Rect2(wall-wall_size*0.5,wall_size),false,Color(RED,0.961*alpha))
	var offset := wall + Vector2(-_direction*0.081,0.028)*h
	ui.draw_texture_rect(mask,Rect2(offset-wall_size*0.34,wall_size*0.68),false,Color(DARK,minf(0.81,0.59*layer)*alpha))
	var spot := Vector2((0.5 + 0.274*_direction)*canvas.x,0.875*h)
	var ground_size := paving_size(h,layer,volume,age)
	if ground_size.x > 1:
		ui.draw_texture_rect(_ground,Rect2(spot-ground_size*0.5,ground_size),false,Color(DARK,alpha))
		var tail := spot + Vector2(_direction*0.087,0.006)*h
		ui.draw_texture_rect(_ground,Rect2(tail-ground_size*0.32,ground_size*0.64),false,Color(RED,0.95*alpha))


func foreground(ui: Control, frame: Playback, budget: bool) -> void:
	if _enabled == Setting.OFF or _count == 0:
		return
	var h := ui.size.y
	var index := _count-1
	var age := frame.time-frame.last_impact
	if _enabled == Setting.REDUCED:
		draw_flash(ui,_contact[index]*ui.size,h,age)
		return
	if age >= AIR_TIME: return
	var fade := 1.0-smoothstep(0.762,Playback.DURATION,frame.time)
	for j in range(maxi(0,index-1),index+1):
		var life := age+(index-j)*frame.interval
		draw_spray(ui,_contact[j]*ui.size,h,life,Vector2(_direction,0),_round,budget,0.0,j,j+1==frame.shots,fade)


static func draw_flash(ui: Control, centre: Vector2, h: float, age: float) -> void:
	if age >= FLASH_TIME: return
	var flash := 1.0 - smoothstep(0.01,FLASH_TIME,age)
	ui.draw_circle(centre,0.063*h*flash,Color(RED,0.40*flash))
	ui.draw_circle(centre,0.029*h*flash,Color(DARK,0.86*flash))


# Same stencil, palette, timing and fan for the fixed duel and the moving DM camera.
# A duel is perfectly side-on: no depth term and its own scoreboard margins.
func draw_spray(ui: Control, centre: Vector2, h: float, age: float, axis: Vector2,
		seed_index: int, budget: bool, depth: float, duel_index := -1, final := true, fade := 1.0) -> void:
	var t := minf(1.0, age/AIR_TIME)
	if t < 0.0 or t >= 1.0: return
	var j := maxi(0,duel_index)
	var side := -1.0 if axis.x < 0.0 else 1.0
	var width := minf(1.35, h/245.0)
	var max_drops := 14 if budget else MAX_DROPS
	var scale := h*(0.517 if final else 0.36)
	var alpha := (1.0 - smoothstep(0.38,1.0,t))*fade
	var size := Vector2(0.87,0.772)*scale*(0.454+1.03*t)
	var core := centre + (axis*0.493+Vector2(0,-0.125))*scale*t
	if duel_index >= 0:
		core.y = clampf(core.y,47.0+size.y*0.35,h-26.0-size.y*0.35)
	if not _air: _stamp()
	ui.draw_set_transform(core,side*(j*0.72-0.418 + t*0.387),Vector2(side,1))
	ui.draw_texture_rect(_air,Rect2(-size*0.5,size),false,Color(RED,alpha*0.74))
	ui.draw_set_transform(Vector2.ZERO)
	var delta := Vector2(0.0,1.058*scale*t*t)
	var drift := axis*scale*t*0.143
	for k in max_drops:
		var slot := (k+seed_index*5+j*7)%MAX_DROPS
		var direction := _directions[slot]
		var ray := axis*direction.x + Vector2(0,direction.y)
		if depth != 0.0:
			# The same fan seen end-on still has lateral spread.
			ray.x += depth*_directions[(slot+11)%MAX_DROPS].y*0.5
		var point := centre + ray*scale*t + delta + drift + Vector2(0,scale*0.078*_vertical[k])
		if duel_index >= 0 and (point.y < 44 or point.y > h*0.88 or point.x < 6 or point.x > ui.size.x-6):
			continue
		var radius := (0.413+0.242*(k%6))*width*(1.0-0.54*t)
		var tone := DARK if k%4==0 else (RED if k%4!=3 else LIGHT)
		var stretch := ray*scale*(0.023 + 0.016*(k%4)) + delta*0.057
		ui.draw_line(point-stretch,point,Color(tone,alpha*0.81),radius*1.42,true)
		ui.draw_circle(point,radius*0.931,Color(tone,alpha))
		if not budget and k%3!=0:
			var offset := _scatter[k]*width
			ui.draw_circle(point+offset,radius*0.52,Color(tone,alpha*0.768))
