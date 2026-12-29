shader_type spatial;
render_mode cull_disabled;

// The starter block uses separate meshes for the panes, frames and rails.
// Project the room behind the glass on the original 2.74 m structural grid.
uniform float night = 0.;
uniform bool late = false;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .24;
	if (world.z < -27.) {
		vec2 suite = (world.xy-vec2(1.2,1.33))/vec2(2.74,2.63);
		vec2 cell = round(suite);
		vec2 p = (suite-cell)*vec2(2.74,2.63);
		float key = fract(dot(cell,vec2(.367,.711))+.59);
		float warm = smoothstep(.16,.39,key);
		vec3 lamp = mix(vec3(.48,.77,1.),vec3(1.,.51,.19),warm);
		vec3 ray = normalize(world-CAMERA_POSITION_WORLD);
		vec2 room = p+ray.xy*.53;
		float pool = exp(-2.6*length(room-vec2(key-.5,.36)));
		float drape = smoothstep(.22,.37,abs(p.x)+key*.27-.19-p.y*.09);
		float weave = .58+.25*cos(40.*p.x+sin(7.*p.y)*.27);
		float blind = smoothstep(.23,.27,p.y+key*.18)*step(.71,key);
		float shelf = (1.-smoothstep(-.37,-.31,room.y)) * step(.04,room.x);
		// A suspended shade, tiny flower pots and a backlit leaf silhouette.
		vec2 shade = room-vec2(.31-key*.61,.32);
		float pendant = 1.-smoothstep(.012,.036,abs(shade.x)-.116+.38*shade.y);
		pendant *= 1.-smoothstep(.046,.089,abs(shade.y));
		pendant += (1.-smoothstep(.005,.021,abs(shade.x)))*step(.06,shade.y);
		vec2 pot = p-vec2(.23-key*.55,-.49);
		float plant = step(.41,key)*(1.-smoothstep(.045,.079,abs(pot.x)-pot.y*.3))*(1.-smoothstep(.05,.085,abs(pot.y)));
		plant += step(.41,key)*(1.-smoothstep(.077,.127,length((pot-vec2(.0,.161))*vec2(1.,.79))));
		float occlusion = mix(1.,weave,drape)*(1.-.83*blind)*(1.-.79*shelf);
		occlusion *= 1.-.88*clamp(plant+pendant*step(.38,key),0.,1.);
		float occupied = late ? step(.57,key) : 1.;
		EMISSION = lamp*(.072+night)*(.51+key*.59+pool*2.7)*occlusion*occupied;
		ALBEDO = mix(vec3(.048,.089,.144),vec3(.23,.29,.34),key)*occlusion;
	}
}
