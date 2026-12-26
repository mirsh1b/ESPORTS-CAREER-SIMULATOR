extends RefCounted

const Chemistry=preload("res://scripts/team_chemistry.gd")

# The large chemistry field arrives before the roster in new checkpoints.
# Prepare its current-version projection on the field worker. Neither a stale
# checkpoint nor a legacy balance version may consume a speculative result.
var source: Dictionary={}
var clean: Dictionary={}
var ready:=false

func build(raw: Dictionary) -> void:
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
