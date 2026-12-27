extends RefCounted
## Low forked rowans on the garden strip. Twigs and berries share the
## promenade batches and stay well outside the window opening.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const UP := Vector3.UP
var _rng := RandomNumberGenerator.new()
var _mesh: Craft
var _root: Node3D

func plant(root: Node3D, craft: Craft, ground: float) -> void:
	_rng.seed = 41955
	_root = root
	_mesh = craft
	craft.swatch("bark","503a32",.83)
	craft.swatch("rime","d9e7f2",.89)
	craft.swatch("rowan","bd331b",.48,.0,.13)
	for side: int in [-1,1]:
		var base := Vector3(-5.65 if side<0 else 6.32,ground,-6.45)
		var fork := base+Vector3(-.21*side,4.26,.12)
		var knee := base.lerp(fork,.52)+Vector3(.26*side,0.,-.13)
		craft.rod(root,base,knee,.156,"bark",8,.13)
		craft.rod(root,knee,fork,.132,"bark",8,.094)
		for j in 6:
			var joint := fork+Vector3(sin(j*2.83)*.11,.22,cos(j*1.72)*.084)
			craft.rod(root,fork,joint,.098-j*.009,"bark",7,.089-j*.009)
			var heading := Vector3(-side*_rng.randf_range(.8,1.),.78+j*.095,_rng.randf_range(-.52,.4))
			if j%3==1: heading.x *= -.67
			_branch(fork,heading.normalized(),1.75+j*.063,.063-j*.003,3)
			fork = joint

func _branch(a: Vector3, dir: Vector3, reach: float, radius: float, depth: int) -> void:
	var b := a+dir*reach
	var joint := a.lerp(b,.48)+Vector3(dir.y,-dir.x,dir.z)*reach*sin(a.y*7.)*.082
	_mesh.rod(_root,a,joint,radius,"bark",5,radius*.86)
	_mesh.rod(_root,joint,b,radius*.86,"bark",5,radius*.61)
	if depth>0 and dir.y<.89:
		_mesh.rod(_root,a+UP*radius,joint+UP*radius*.86,radius*.55,"rime",4,radius*.48)
		_mesh.rod(_root,joint+UP*radius*.86,b+UP*radius*.71,radius*.48,"rime",4,radius*.33)
	if depth == 0:
		if _rng.randf() < .28: _cluster(b)
		return
	for i in (3 if depth == 1 else 2):
		var twig := dir.rotated(Vector3.BACK,_rng.randf_range(.24,.74)*(1. if i==0 else -1.))
		twig = twig.rotated(UP,_rng.randf_range(-.83,.83))
		if i == 2: twig = (dir+UP*.6).normalized()
		var start := b if i==0 else joint.lerp(b,_rng.randf_range(.0,.84))
		_branch(start,twig,reach*_rng.randf_range(.56,.78),radius*.55,depth-1)

func _cluster(tip: Vector3) -> void:
	var center := tip-UP*.084
	_mesh.rod(_root,tip,center,.008,"bark",4)
	for i in 9:
		var r := .078*sqrt(i/9.)
		var p := center+Vector3(r*cos(i*2.4),-.046+.6*r,r*sin(i*2.4))
		_mesh.egg(_root,p,Vector3.ONE*.029,"rowan",5,3)
	_mesh.egg(_root,center+UP*.021,Vector3(.073,.032,.064),"rime",6,4)
