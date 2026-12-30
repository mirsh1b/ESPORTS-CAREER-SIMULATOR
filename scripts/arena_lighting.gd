extends RefCounted

## Only the opaque 3D worlds need contact shading. The desktop, transparent
## actor atlas and low-power paths keep their original render targets.
static func contact_shadows(env: Environment, full: bool) -> void:
	if not env or RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	if full and not env.ssao_enabled:
		env.ssao_radius = 0.82
		env.ssao_intensity = 1.53
		env.ssao_power = 1.3
		env.ssao_light_affect = 0.54
		env.ssao_detail = 0.74
		env.ssao_horizon = 0.082
		env.ssao_sharpness = 0.91
		# Short-range bounce from the paving, restricted to opaque worlds.
		env.ssil_radius = 1.12
		env.ssil_intensity = 0.63
		env.ssil_normal_rejection = 0.94
		env.ssil_sharpness = 0.93
	env.ssil_enabled = full
	env.ssao_enabled = full
