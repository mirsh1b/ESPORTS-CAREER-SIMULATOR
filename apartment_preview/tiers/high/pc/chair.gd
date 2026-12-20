extends "res://apartment_preview/room/chair.gd"

## Graphite upholstered task chair. Keep the pneumatic slide and seat latches
## under the same interaction limits; only non-contact geometry is changed.
func _seat_color(a:float,b:float) -> Color:
	var wear := .074*exp(-3.92*(pow(a-.29,2.)+pow(b+.14,2.)))
	return Color("424c4e").lerp(Color("75766d"),.035+wear+.021*cos(a*14.1+b*4.2))

func _seat_point(a:float,b:float) -> Vector3:
	var p:=super._seat_point(a,b)
	# Suppress the old seat repair wrinkle at this fitting's free edge.
	p.y+=exp(-19.*pow(a-.76,2.)-99.*pow(b+.94,2.))*.0038
	return p
