extends RefCounted

## Hand registration at the original 19 mm keyboard and narrow ball mouse.
## Angles are calibrated on the phalanx skin, not the centre of each bone.
## Each row: bend (MCP/PIP/DIP), spread, then optional first contact and
## bottom-out pairs. Degree data stays editable; no per-frame mesh queries.
const KEY_TOUCH:=Vector3(.651,.511,.515) # index D, middle W/S, ring A
const MOUSE_TOUCH:=.484
const MOUSE_TRAVEL:=.289

const KEYS:=[
	[Vector3(8.3734, 47.7836, 70.2988), Vector3(-0.4889, -0.4302, -0.9166),
		Vector3(12.5326, 49.7455, 71.0772), Vector3(-0.5451, -0.5065, -0.9479),
		Vector3(16.2326, 50.9216, 71.3582), Vector3(-0.6296, -0.6203, -0.9954)],
	[Vector3(7.1155, 44.9862, 62.1589), Vector3(-3.5255, -2.4764, -1.0047),
		Vector3(10.5093, 46.5287, 62.7441), Vector3(-3.6337, -2.6419, -1.0828),
		Vector3(13.9814, 47.6016, 63.0583), Vector3(-3.7584, -2.8325, -1.1749)],
	[Vector3(5.6168, 48.0271, 69.4492), Vector3(-2.2164, 0.2602, 1.7255),
		Vector3(9.2118, 50.2323, 70.2780), Vector3(-2.3015, 0.1461, 1.6795),
		Vector3(12.7168, 51.7397, 70.6931), Vector3(-2.4069, 0.0039, 1.6197)],
	[Vector3(9.4557, 48.9243, 63.7619), Vector3(-7.1004, -6.1606, -3.4576)],
	[Vector3(1.2865, 20.1946, 42.8910), Vector3(29.4677, 19.1058, 12.1804)],
]

const MOUSE:=[
	[Vector3(1.4783, 28.2240, 36.1967), Vector3(0.3803, 1.3687, 1.6031),
		Vector3(2.2444, 29.3312, 35.8714), Vector3(0.4439, 1.4855, 1.6199),
		Vector3(3.7535, 30.3964, 36.2608), Vector3(0.5055, 1.5959, 1.6710)],
	[Vector3(-0.4382, 32.2711, 40.5699), Vector3(12.0805, 5.9094, 6.1715)],
	[Vector3(15.5744, 53.3545, 64.5404), Vector3(17.5969, 9.9378, 1.6815)],
	[Vector3(14.7191, 67.6652, 88.5554), Vector3(-0.3492, -2.3305, 5.1123)],
	[Vector3(8.0000, 11.0000, 26.0000), Vector3(-30.8122, -11.8497, 10.0751)],
]

## Wrist frame before the animated mouse drag and W/S travel are applied.
## Both wrists rest below the knuckles instead of staying plank-flat.
static func anchor(right:bool,_taps:Vector4,_click:float) -> Transform3D:
	if right:
		return Transform3D(Basis.from_euler(Vector3(0.23038346, 1.52716310, 0.03490659)),Vector3(0.701000, 0.778600, 0.769000))
	return Transform3D(Basis.from_euler(Vector3(0.20071286, 1.59697627, 0.05235988)),Vector3(0.737000, 0.807000, 1.267000))

static func desk_pose(h:Node3D,contact:float,taps:Vector4,click:float, from_switch:=false) -> void:
	var right:bool=h.right
	var w:=clampf(contact,0.,1.)
	var strikes:=Vector4.ZERO if right else taps
	var button:=click if right else 0.
	if h._grip==-1. and h._desk_contact==w and h._fingers==strikes and h._tap==button and h._pointing==0. and h._pinch==0.:
		return
	h._pointing=0.
	h._thumb_out=0.
	h._pinch=0.
	h._desk_contact=0.
	h._fingers=Vector4.ZERO
	h._tap=0.
	h._grip=.325
	# During the transition begin from the actual hanging arm. No rest-pose
	# snap at either end; interpolation never stretches an individual bone.
	if w<1.:
		# A power reach supplies its actual pointing pose, not relaxed grip.
		if not from_switch:
			h.relaxed(.325)
		if w<=0.:
			return
	var pose:=MOUSE if right else KEYS
	for digit in 5:
		var row:Array=pose[digit]
		var flex:Vector3=row[0]
		var spread:Vector3=row[1]
		if row.size()==6:
			var pressure:float=button if right else strikes[digit]
			var edge:float=MOUSE_TOUCH if right else KEY_TOUCH[digit]
			var travel:float=MOUSE_TRAVEL if right else 1.-edge
			if pressure<edge:
				var hover:=smoothstep(.0,edge,pressure)
				flex=flex.lerp(row[2],hover)
				spread=spread.lerp(row[3],hover)
			else:
				var bottom:=clampf((pressure-edge)/travel,0.,1.)
				flex=row[2].lerp(row[4],bottom)
				spread=row[3].lerp(row[5],bottom)
		# Tendons move adjacent fingers slightly. Never move an active pad
		# away from its own key, or lift the thumb off the mouse's flank.
		if not right:
			var rise:=.0
			match digit:
				0: rise=.87*strikes.y+.19*strikes.z
				1: rise=.48*strikes.x+.66*strikes.z
				2: rise=.73*strikes.y+.24*strikes.x
				3: rise=.27*strikes.y+1.38*strikes.z
				4: rise=.43*strikes.x+.18*strikes.y
			flex-=Vector3(1.,.51,.063)*rise
		elif digit==1:
			flex-=Vector3(.51,.28,.16)*button
		var point:Vector3=h._base(digit)
		var base_angles:float=.073*digit if digit<4 else .18
		var reach:=smoothstep(base_angles,1.,w)
		for j in 3:
			var bend:=deg_to_rad(flex[j])
			var angle:=deg_to_rad(spread[j])
			var direction:=Vector3(sin(angle)*cos(bend),-sin(bend),-cos(angle)*cos(bend))
			var up:=Vector3(-h._sign,.205,.165) if digit==4 else Vector3.RIGHT.cross(direction)
			if reach<1.:
				var before:Basis=h._skeleton.get_bone_pose(1+digit*3+j).basis
				var x:=up.cross(-direction).normalized()
				var basis:=before.slerp(Basis(x,(-direction).cross(x),-direction),reach)
				direction=-basis.z
				up=basis.y
			h._set_segment(digit,j,point,direction,up)
			point+=direction*(float(h.DIGITS[digit][3+j])*.001)
	h._grip=-1.
	h._desk_contact=w
	h._tap=button
	h._fingers=strikes

## Let go of both flanks before moving the forearm across the mouse.
## The chair reach itself is eased. Expand its very slow tail to a short
## clearance arc, then hand control back to the wider passing movement.
static func clearance(wrist:Vector3,target:Vector3,reach:float,typing:float) -> Vector3:
	var d:=clampf(1.-reach,0.,1.)
	var offset:=Vector3.ZERO
	if d>0. and d<.33:
		var separation:=target-wrist
		offset.x=separation.x*.37*(1.-smoothstep(.013,.083,d))
		offset.z=separation.z*.94*(1.-smoothstep(.021,.235,d))
		offset.y=.018*smoothstep(0.,.229,pow(d,1./3.))*(1.-smoothstep(.051,.33,d))
	# Keep the edge pads just over the wheel as the seated grip changes.
	offset.y+=.0059*smoothstep(.0,.034,typing)*(1.-smoothstep(.295,.418,typing))
	return offset

## Call after Hand.indicate() in the seated power-button gesture. The
## pointer is not needed at the button until later. Reuse its first pose
## as our outgoing blend target and delay straightening until we lift.
static func switch_release(h:Node3D,lift:float) -> float:
	if lift<.19:
		desk_pose(h,1.-smoothstep(.032,.19,lift),Vector4.ZERO,0.,true)
	return .017*smoothstep(.0,.068,lift)*(1.-smoothstep(.116,.26,lift))
