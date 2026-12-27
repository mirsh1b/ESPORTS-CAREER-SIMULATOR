shader_type spatial;
render_mode cull_disabled;

// The starter block uses separate meshes for the panes, frames and rails.
// Project the room behind the glass on the original 2.74 m structural grid.
uniform float night = 0.;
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
		float occlusion = mix(1.,weave,drape)*(1.-.83*blind)*(1.-.79*shelf);
		EMISSION = lamp*(.18+night)*(.52+key*.51+pool*1.45)*occlusion;
		ALBEDO = mix(vec3(.048,.089,.144),vec3(.23,.29,.34),key)*occlusion;
	}
}
