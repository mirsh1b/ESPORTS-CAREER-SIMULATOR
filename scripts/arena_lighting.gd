extends RefCounted

## Only the opaque 3D worlds need contact shading. The desktop, transparent
## actor atlas and low-power paths keep their original render targets.
static func contact_shadows(env: Environment, full: bool) -> void:
	if not env or RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	if full and not env.ssao_enabled:
		env.ssao_radius = 0.65
		env.ssao_intensity = 1.25
		env.ssao_power = 1.3
		env.ssao_light_affect = 0.38
		env.ssao_detail = 0.68
	env.ssao_enabled = full
