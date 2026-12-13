extends RefCounted

# Read-only animation curves for a confirmed timeline cue. The final accent
# belongs to the event, never to this preview. No state or per-frame RNG.
static func _accent(t: float, peak: float, width: float) -> float:
	return smoothstep(peak-width*0.68,peak,t)*(1.0-smoothstep(peak,peak+width,t))

static func cue(style: String, weapon: String, serial: int, code: int, precision: float, zone: String, until: float) -> Vector4:
	if until<0.0 or until>=0.817: return Vector4.ZERO
	# A stable personal signature plus a different phrase per encounter.
	# The cosmetic label is just a salt, not a physical parameter.
	var signature := (code ^ weapon.hash()) & 0x7fffffff
	var phrase := (signature ^ ((serial & 0x7fffffff)*0x1e35a7bd)) & 0x7fffffff
	phrase = ((phrase ^ (phrase>>16))*0x45d9f3b) & 0x7fffffff
	phrase = phrase ^ (phrase>>16)
	var character := float(signature & 255)/255.0
	var pace := float(phrase & 255)/255.0
	var offset := float((phrase>>8) & 255)/255.0
	var choice := (phrase>>16) & 7
	var side := -1.0 if (code & 2) else 1.0
	if ((phrase>>20) & 3)==0: side = -side

	# The main movement precedes the small shoulder accents. Lift starts
	# earlier with higher dexterity, but never changes the event time.
	var head := zone=="HEAD"
	var span := 0.177 if head else (0.382 if zone=="LEGS" else 0.322)
	span *= lerpf(0.89,1.04,pace)
	var lift := 0.139+0.155*clampf(precision,0.0,1.0)+0.026*character
	var beats := 1 if choice==0 else 2
	var reach := 0.36+0.24*offset
	var return_weight := 0.48+0.36*pace
	var depth := 0.57+0.18*character if choice>=6 else 0.13+0.19*offset
	match style:
		"TAP": # Quiet, upright anticipation; only the real event punctuates it.
			span *= 0.71
			beats = 0
			reach *= 0.52
			depth = 0.055+0.13*offset
		"FLICK": # Compact counter-lean and a late, sharper arm arc.
			span *= 0.62
			beats = 1
			return_weight = 1.47+0.27*offset
			depth = 0.10+0.15*pace
		"SPRAY": # Low, sustained silhouette with staggered shoulder accents.
			span *= 1.12
			beats = 2 if choice<2 else 3
			depth = 0.70+0.28*offset
			reach *= 0.62
		"MOVEMENT": # Wider weight transfer, sometimes crossing the centre.
			beats = 1 if choice<3 else 2
			reach = 0.77+0.22*character
			return_weight = 0.85+0.86*offset
			depth = 0.15+0.23*pace
	if until>=span+lift: return Vector4.ZERO
	var arms := 1.0-smoothstep(span,span+lift,until)
	# A practiced character settles into the pose sooner with less
	# visible correction. Style remains independent of that skill.
	var control := clampf(precision,0.0,1.0)
	arms = lerpf(arms*arms,1.0-(1.0-arms)*(1.0-arms),control)
	if style=="FLICK": arms *= arms
	var progress := 1.0-until/(span+lift)
	var settle := smoothstep(0.49,1.0,progress)
	var sway := side*reach*(smoothstep(0.0,0.52,progress)-return_weight*settle)
	var crouch := depth*smoothstep(0.08,0.70,progress)*(1.0-0.09*settle)
	var shoulders := 0.0
	if beats>0 and until<span:
		var t := 1.0-until/span
		if head: beats = 1
		if beats==1:
			shoulders = (0.24+0.16*pace)*_accent(t,0.39+0.09*offset,0.32)
		else:
			shoulders = 0.43*_accent(t,0.15+0.06*offset,0.20)
			shoulders += (0.30+0.16*character)*_accent(t,0.60-0.05*offset if beats==2 else 0.42+0.03*pace,0.19)
			if beats==3: shoulders += 0.35*_accent(t,0.71+0.04*offset,0.17)
		shoulders *= smoothstep(0.022,0.053,until)*lerpf(1.0,0.79,control)
	return Vector4(arms,minf(0.55,shoulders),clampf(sway,-1.0,1.0),crouch)
