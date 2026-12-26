extends RefCounted

const Chemistry=preload("res://scripts/team_chemistry.gd")
const CORE:=&"NRNativeCoreV1"
const PROJECT:=&"career_chemistry_v1"

# The large chemistry field arrives before the roster in new checkpoints.
# Prepare its current-version projection on the field worker. Neither a stale
# checkpoint nor a legacy balance version may consume a speculative result.
var source: Dictionary={}
var clean: Dictionary={}
var ready:=false

func build(raw: Dictionary) -> void:
	# Only the unmodified version-2 rules are implemented by this accelerator.
	# A missing module or any non-canonical edge declines the entire graph.
	if Chemistry.BALANCE_VERSION==2 and raw.size()>=128 and OS.get_environment("NR_DISABLE_NATIVE")!="1" and ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,PROJECT):
		var result: Variant=ClassDB.class_call_static(CORE,PROJECT,raw)
		if result is Dictionary and not result.is_empty():
			source=raw
			clean=result
			ready=true
			return
	var detached: Dictionary={Chemistry.FIELD:raw,Chemistry.BALANCE_KEY:Chemistry.BALANCE_VERSION}
	Chemistry.normalize(detached)
	if is_same(detached[Chemistry.FIELD],raw): return
	source=raw
	clean=detached[Chemistry.FIELD]
	ready=true

func apply_if_current(c: Dictionary) -> bool:
	if not ready or not is_same(c.get(Chemistry.FIELD),source) or int(c.get(Chemistry.BALANCE_KEY,0))<Chemistry.BALANCE_VERSION: return false
	c[Chemistry.FIELD]=clean
	c[Chemistry.BALANCE_KEY]=Chemistry.BALANCE_VERSION
	source={}
	ready=false
	return true
