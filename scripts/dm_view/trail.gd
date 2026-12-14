extends RefCounted

# A short-lived path sample, never a save payload. Indices point into the
# exact unsorted roster for one slice. X/Z are floor coordinates and Y is
# heading on the floor, not elevation. Every footfall belongs to one sample.
const DOWN := 1
const FOCUS := 2
const ALERT := 4
const STEP := 8
const FLAGS := 15
const GENERATION := 4
const HZ := 10
const TICKS_PER_MINUTE := HZ*60
const WINDOW := 12
const REPLY_DELAY := 0.117
const REPLY_RATE := 8.6

class Frame:
	var pose := PackedVector3Array()
	var states := PackedInt32Array()
	var attention := PackedStringArray()
	var audio: Array = []

# First contact number in this visit, even if no viewport was observing.
var first := 0
var profiles := PackedByteArray()
var sequence := 0
var frames := []
var at := PackedInt32Array()
var pairs := PackedInt32Array()
var codes := PackedInt32Array()
var return_at := PackedInt32Array()
# Upper bound for an unsuspecting recipient's possible reply. Only the
# already-scored outcome decides whether that reaction is ever shown.
var reply := PackedByteArray()

static func reply_ticks(deviation: float) -> int:
	return ceili((REPLY_DELAY+deviation/REPLY_RATE)*HZ)

func append_pair(a: int,b: int,tick: int,response_ticks: int = 0) -> void:
	pairs.append((a<<5)|b)
	at.append(tick)
	codes.append(-1)
	reply.append(response_ticks)
