shader_type canvas_item;
render_mode unshaded;

// Project the existing alpha silhouette onto the display surface.
void fragment() {
	vec2 uv = UV - vec2(.012, .060);
	vec2 d = vec2(.013,.019);
	float a = texture(TEXTURE,uv).a * 4.0;
	a += 2.0 * (texture(TEXTURE,uv+d).a + texture(TEXTURE,uv-d).a);
	d.x = -d.x;
	a += 2.0 * (texture(TEXTURE,uv+d).a + texture(TEXTURE,uv-d).a);
	d *= 2.0;
	a += texture(TEXTURE,uv+d).a + texture(TEXTURE,uv-d).a;
	d.x = -d.x;
	a += texture(TEXTURE,uv+d).a + texture(TEXTURE,uv-d).a;
	vec4 paint = COLOR;
	float falloff = smoothstep(.0,.06,UV.x) * (1.0 - smoothstep(.94,1.0,UV.x))
		* (1.0 - smoothstep(.89,1.0,UV.y)) * smoothstep(.01,.12,UV.y);
	float shade = .64 * (a / 16.0) * falloff;
	float opacity = paint.a + (1.0 - paint.a) * shade;
	vec3 surface = max((paint.rgb - .45) * 1.06 + .47,vec3(0.));
	COLOR = vec4(surface * paint.a / max(.0001,opacity),opacity);
}
