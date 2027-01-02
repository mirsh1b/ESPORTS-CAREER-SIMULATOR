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
	var levels := PackedFloat32Array()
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
# Acceptance, physical fire and later respawn are distinct moments. Every
# pending pair is completed on the simulation clock, never by a renderer.
var due_at := PackedInt32Array()
var fired_at := PackedInt32Array()
var return_at := PackedInt32Array()
var pre_scored := false
var closed := false
# Upper bound for an unsuspecting recipient's possible reply. Only the
# already-scored outcome decides whether that reaction is ever shown.
var reply := PackedByteArray()

static func reply_ticks(deviation: float) -> int:
	return ceili((REPLY_DELAY+deviation/REPLY_RATE)*HZ)

func append_pair(a: int,b: int,tick: int,response_ticks: int,code: int) -> void:
	pairs.append((a<<5)|b)
	at.append(tick)
	codes.append(code)
	reply.append(response_ticks)
	var fire := tick+(response_ticks if (code>>6)!=a else 0)
	# Keep the authority's order when a previously chosen rival must turn.
	if not due_at.is_empty(): fire = maxi(fire,due_at[due_at.size()-1])
	due_at.append(fire)


func valid_results(population: int) -> bool:
	if not closed or frames.size()<2 or frames.size()>WINDOW+1 or population<1 or population>32: return false
	var count := codes.size()
	if pairs.size()!=count or at.size()!=count or reply.size()!=count or due_at.size()!=count or fired_at.size()!=count or return_at.size()!=count:
		return false
	var end := frames.size()-1
	var claimed := 0
	var last_tick := 0
	var last_due := 0
	for i in count:
		var tick := at[i]
		var due := due_at[i]
		var fire := fired_at[i]
		if tick<maxi(1,last_tick) or tick>end or due<tick or due<last_due or due>WINDOW or fire!=mini(due,end) or return_at[i]<=fire:
			return false
		last_tick = tick
		last_due = due
		var a := pairs[i]>>5
		var b := pairs[i]&31
		if a<0 or a>=population or b>=population or a==b: return false
		var bits := (1<<a)|(1<<b)
		if (claimed&bits)!=0: return false
		claimed |= bits
		var code := codes[i]
		var winner := code>>6
		var loser := (code>>1)&31
		if code<0 or not ((a==winner and b==loser) or (a==loser and b==winner)): return false
		if tick+int(reply[i])>WINDOW: return false
		var expected := tick+(int(reply[i]) if winner!=a else 0)
		if i>0: expected = maxi(expected,due_at[i-1])
		if due!=expected: return false
	return true
