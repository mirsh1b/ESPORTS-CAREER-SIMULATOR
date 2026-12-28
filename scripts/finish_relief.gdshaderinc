// Screen-space surface gradient from the existing material samples.
// No tangent attribute or extra normal texture required for the vertex batches.
vec3 relief_normal(vec3 pos, vec3 n, float height, float fade) {
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec3 r1 = cross(dy,n);
	vec3 r2 = cross(n,dx);
	float det = dot(dx,r1);
	vec3 gradient = (r1*dFdx(height) + r2*dFdy(height)) * sign(det);
	gradient /= max(abs(det),0.0000001);
	// Clamp jumps at UV seams and grazing angles before normalization.
	return normalize(n - gradient*fade*inversesqrt(1.0+5.0*dot(gradient,gradient)));
}
