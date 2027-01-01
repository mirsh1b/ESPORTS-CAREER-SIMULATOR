extends SceneTree
# Fast, headless regression for the lossless culling proof and mip worker.
const Visibility=preload("res://apartment_preview/art/street_visibility.gd")
const Occlusion=preload("res://apartment_preview/shell/occlusion.gd")
const Mips=preload("res://apartment_preview/room/capture_mipmaps.gd")
const Spec=preload("res://apartment_preview/tiers/spec.gd")
func _initialize():call_deferred("_run")
func _run():
	var planes:Array[Plane]=[
		Plane(Vector3.RIGHT,1.),Plane(Vector3.LEFT,1.),
		Plane(Vector3.UP,1.),Plane(Vector3.DOWN,1.),
		Plane(Vector3.BACK,1.),Plane(Vector3.FORWARD,1.)]
	assert(Visibility.aperture_in_frustum(AABB(Vector3(-.2,-.2,-.2),Vector3(.4,.4,.4)),Transform3D.IDENTITY,planes))
	assert(not Visibility.aperture_in_frustum(AABB(Vector3(2.,0.,0.),Vector3(.4,.4,.4)),Transform3D.IDENTITY,planes))
	assert(Visibility.aperture_in_frustum(AABB(Vector3(.90,0.,0.),Vector3(.4,.4,.4)),Transform3D.IDENTITY,planes))
	var apt:=Node3D.new()
	apt.set_meta("tier_spec",Spec.get_spec(&"starter"))
	var shell:=Node3D.new()
	shell.name="Shell"
	apt.add_child(shell)
	root.add_child(apt)
	Occlusion.add_wall(shell,Transform3D(Basis.IDENTITY,Vector3(3.4,1.25,2.0)),Vector3(6.7,2.4,.15))
	var culler:=Visibility.new()
	culler.configure(apt)
	apt.add_child(culler)
	var aperture:=AABB(Vector3(1.3,1.0,-.2),Vector3(1.4,.65,.4))
	assert(culler._covered(aperture,Vector3(1.95,1.50,3.8)))
	assert(not culler._covered(aperture,Vector3(1.95,1.50,1.0)))
	assert(not culler._covered(aperture,Vector3(1.95,1.50,2.0)))
	var cam:=Camera3D.new()
	cam.position=Vector3(2.0,1.6,3.7)
	apt.add_child(cam)
	cam.make_current()
	var baseline:=cam.cull_mask
	cam.look_at(cam.position+Vector3.BACK)
	culler._process(0.)
	assert((cam.cull_mask&Visibility.EXTERIOR_MASK)==0)
	cam.look_at(cam.position+Vector3.FORWARD)
	# The viewer's own room deliberately fails open for an in-frustum
	# aperture (the artificial wall proof was checked directly above).
	culler._process(0.)
	assert(cam.cull_mask==baseline)
	cam.position=Vector3(1.95,1.5,1.0)
	cam.look_at(Vector3(1.95,1.5,0.0))
	culler._process(0.)
	assert(cam.cull_mask==baseline)
	# No clipping proof is allowed next to the window/near plane.
	cam.position=Vector3(1.95,1.5,.05)
	cam.look_at(Vector3(1.95,1.5,0.0))
	culler._process(0.)
	assert(cam.cull_mask==baseline)
	# Restore only layers previously present, not a bespoke camera's
	# intentionally disabled layer.
	var custom:=baseline & ~(1<<16)
	cam.cull_mask=custom
	cam.position=Vector3(1.95,1.5,3.8)
	cam.look_at(cam.position+Vector3.BACK)
	culler._process(0.)
	assert((cam.cull_mask&Visibility.EXTERIOR_MASK)==0)
	cam.position=Vector3(1.95,1.5,1.0)
	cam.look_at(Vector3(1.95,1.5,0.0))
	culler._process(0.)
	assert(cam.cull_mask==custom)
	cam.cull_mask=baseline
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	culler._process(0.)
	assert(cam.cull_mask==baseline)
	apt.free()
	var bytes:=PackedByteArray()
	bytes.resize(128*96*4)
	for i in bytes.size():bytes[i]=(i*37+(i>>10)*13)%256
	var a:=Image.create_from_data(128,96,false,Image.FORMAT_RGBA8,bytes)
	var b:=a.duplicate() as Image
	a.generate_mipmaps()
	await Mips.prepare(self,b)
	assert(a.get_data()==b.get_data() and a.get_mipmap_count()==b.get_mipmap_count())
	print("Apartment lossless render optimization OK")
	quit()
