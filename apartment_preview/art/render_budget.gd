extends RefCounted

## Change only the 3D buffer, keeping the desktop, hints and mouse coordinates
## pixel-matched. Never interpret a frame limiter or simulation work as GPU load.
const SCALES := [1.0, 0.85, 0.72]
var level := 0
var _warmup := 36
var _samples := 0
var _over := 0
var _under := 0

func sample(gpu_ms: float) -> bool:
	if not is_finite(gpu_ms) or gpu_ms <= 0.0:
		return false
	if _warmup > 0:
		_warmup -= 1
		return false
	_samples += 1
	if gpu_ms > 17.0: _over += 1
	if gpu_ms < 9.5: _under += 1
	if _samples < 90: return false
	var previous := level
	if _over >= 68 and level < SCALES.size()-1:
		level += 1
	elif _under >= 84 and level > 0:
		level -= 1
	_samples = 0
	_over = 0
	_under = 0
	if level == previous: return false
	_warmup = 36
	return true

func apply(view: SubViewport) -> void:
	var scale_factor := maxf(SCALES[level],minf(1.0,720.0/maxi(1,view.size.y)))
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale_factor < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale_factor
	view.msaa_3d = Viewport.MSAA_2X if level == 0 else Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	var env := view.find_world_3d().environment
	if env:
		env.ssil_enabled = level < 2
