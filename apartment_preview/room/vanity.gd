extends "res://apartment_preview/room/kit.gd"
## Local +Z points into the bathroom. Keep the cabinet glazing and the
## sink cutout free. Fixed objects share one mesh per room.
var tier:StringName
const BRASS:=Color("d4a875")
const JADE:=Color("407978")
const MILK:=Color("eae4cf")
const INK:=Color("283542")

func populate() -> void:
	match tier:
		&"starter":
			push(Vector3(5.788,1.523,3.376))
			_sconce(.383,.40,.0)
			# Hand painted ceramic border above the medicine cabinet.
			for i in 12:
				var p:=Vector3(-.442+.097*i,.502,-.126)
				box(p,Vector3(.095,.092,.012),"ceramic",MILK,.004)
				for j in 4:
					var spin:=Basis(FRONT,PI*.5*j+.785)
					ellipsoid(p+FRONT*.006+spin.y*.022,Vector3(.008,.017,.0025),
						"enamel",JADE if i%2 else Color("668ba4"),9,5,spin)
				cylinder(p+FRONT*.006,p+FRONT*.009,.008,"ceramic",BRASS,10)
			# A shallow soap rest and a half-used pink bar on the shelf.
			box(Vector3(-.062,-.408,.063),Vector3(.106,.016,.076),"enamel",JADE,.007)
			ellipsoid(Vector3(-.064,-.393,.065),Vector3(.043,.013,.028),"ceramic",Color("e7a699"))
			pop()
		&"middle":
			push(Vector3(4.939,1.544,2.605))
			_sconce(.322,.51,-.029)
			for side in [-1,1]:
				for i in 6:
					box(Vector3(side*(.33+.041*i),-.054,-.02),Vector3(.038,1.104,.015),
						"ceramic",Color("3c6965").lerp(JADE,.5+.5*sin(i*1.7)),.004)
			_pump(Vector3(-.276,-.607,.245),JADE)
			_vase(Vector3(.271,-.607,.157),MILK)
			pop()
		&"high":
			push(Vector3(4.799,1.481,4.041),Basis(UP,PI))
			# Bronze trim and a shallow cantilever shelf under the mirror.
			box(Vector3(0,-.418,.013),Vector3(.551,.019,.125),"black_glass",INK,.005)
			box(Vector3(0,-.414,.076),Vector3(.548,.006,.003),"metal",BRASS)
			var jar:=Vector3(-.196,-.408,.019)
			cylinder(jar,jar+UP*.082,.042,"ceramic",Color("95643d"),24)
			cylinder(jar+UP*.081,jar+UP*.093,.03,"metal",BRASS,20)
			for i in 7:
				cylinder(jar+UP*.091,jar+Vector3((i-3)*.016,.226+.018*cos(i),.021*sin(i)),.0016,"walnut",MILK,6)
			for i in 3:
				var p:=Vector3(.074+.058*i,-.408,.019)
				var h:=.045+i*.02
				cylinder(p,p+UP*h,.024,"ceramic",INK,16)
				cylinder(p+UP*h,p+UP*(h+.009),.025,"metal",BRASS,16)
				cylinder(p+UP*.014,p+UP*.030,.0246,"paper",MILK,16)
			for side in [-1,1]:
				box(Vector3(.28*side,0,-.001),Vector3(.005,.73,.01),"metal",BRASS)
			pop()

func _sconce(y:float,width:float,wall:float) -> void:
	var c:=Vector3(0,y,wall)
	box(c+FRONT*.013,Vector3(.153,.049,.048),"metal",BRASS,.007)
	box(c+FRONT*.058,Vector3(width+.024,.036,.078),"iron",INK,.008)
	cylinder(c-RIGHT*width*.5+Vector3(0,-.018,.076),
		c+RIGHT*width*.5+Vector3(0,-.018,.076),.014,"bulb",MILK,18)

func _pump(p:Vector3,color:Color) -> void:
	lathe(p,[Vector2(.031,0),Vector2(.037,.008),Vector2(.037,.11),Vector2(.017,.127)],"ceramic",color)
	cylinder(p+UP*.121,p+UP*.15,.012,"metal",BRASS)
	box(p+Vector3(.017,.15,0),Vector3(.064,.009,.019),"metal",BRASS,.003)
	cylinder(p+UP*.038,p+UP*.079,.0375,"paper",MILK,28)

func _vase(p:Vector3,tint:Color) -> void:
	lathe(p,[Vector2(.042,0),Vector2(.056,.026),Vector2(.053,.081),
		Vector2(.022,.115),Vector2(.021,.144),Vector2(.016,.143),Vector2(.015,.118)],"ceramic",tint)
	for i in 5:
		var angle:=Basis(UP,i*2.4)
		var stem:=angle*Vector3(.085,.18+.07*sin(i),0)
		var a:=p+UP*.123
		cylinder(a,a+stem,.0018,"leaf",JADE,6)
		for j in 6:
			var spin:=angle*Basis(UP,j*PI)*Basis(FRONT,.53)
			ellipsoid(a+stem*(.16*j+.16)+spin.x*.018,Vector3(.027,.005,.014),
				"leaf",Color("619578").lerp(Color("aec28d"),j*.13),10,6,spin)
