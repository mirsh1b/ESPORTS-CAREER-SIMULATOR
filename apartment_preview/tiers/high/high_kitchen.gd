extends "res://apartment_preview/tiers/common/kitchen_adapter.gd"
const HighFridge:=preload("res://apartment_preview/tiers/high/fridge.gd")
const HighCounters:=preload("res://apartment_preview/tiers/high/counter.gd")

func _ready()->void:
	tier_id=Spec.HIGH
	fridge=HighFridge.new()
	super._ready()

func _window_dressing() -> WindowDressing:
	var dressing:=super._window_dressing()
	dressing.flush_left=true
	return dressing

func _furnish(c:Craft)->void:
	# The inherited Patina pass still shades the six calibrated drinks,
	# the return crate and the existing cloth. Its keys also come from the
	# old counters historically; preserve the palette, not the geometry.
	Wares.set_palette(c)
	for i in 5:
		c.swatch("glazed_%d"%i,"c2b9ae",.64)
	for row:Array in [
		["chrome","b6bbb9",.40,.58],["brushed","969e9c",.52,.40],
		["basin","969996",.40,.55],["shadow_steel","667274",.53,.39],
		["toast","b39a79",.86,0.],["pulp","e5c886",.84,0.],
		["cream_cheese","ddba59",.62,0.],["sagechair","83786a",.78,0.],
		["pot_saucer","b8ae98",.66,.02],["terracotta","b78a5a",.81,.02],
		["soil","604927",.91,0.],["roots","877456",.92,0.],
		["thread_cord","8c8576",.88,0.],["oak_dark","51463a",.68,0.],
		["thread","dcd2ae",.86,0.],["checker","c7bcac",.77,0.],
		["water","a9c2c32f",.24,.05]
	]:
		if not c.materials.has(row[0]):
			c.swatch(row[0],row[1],row[2],row[3])
	HighCounters.new().build(self,c)
