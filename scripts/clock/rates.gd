extends RefCounted

const MatchRoomView = preload("res://scripts/faceit/match_room.gd")
const MorningSkipSpeed = preload("res://scripts/morning_skip_speed.gd")
const CLOCK_SPEEDS := [1.0, 5.0]
const DM_WATCH_SPEEDS := [1.0, 2.0, 3.0, 4.0, 8.0, 16.0, 32.0]
const CLOCK_MAX_SPEED := 0.0 # No artificial delay between settled steps.
const CLOCK_FALLBACK_SPEED := 1.0
const MORNING_SPEEDS := MorningSkipSpeed.SPEEDS
const ROOM_CLOCK_SPEEDS := MatchRoomView.ROOM_CLOCK_SPEEDS
const CLOCK_MINUTES_PER_SECOND := 5.0


# This is an in-memory choice, not a save-schema field. Missing/invalid
# inputs and stale values use the normal ×1 route, never implicit MAX.
static func ordinary(value: Variant) -> float:
	if value is int or value is float:
		var candidate:=float(value)
		if is_finite(candidate) and (candidate==CLOCK_MAX_SPEED or candidate in CLOCK_SPEEDS):
			return candidate
	return CLOCK_FALLBACK_SPEED


static func step_interval(minutes: int,rate: float) -> float:
	var selected:=ordinary(rate)
	return 0.0 if selected==CLOCK_MAX_SPEED else float(minutes)/CLOCK_MINUTES_PER_SECOND/selected
