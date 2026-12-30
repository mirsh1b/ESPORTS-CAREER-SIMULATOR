extends RefCounted
## Full restore of a detached old save: one producer owns the open FileAccess
## handle and both initialized digests; only the caller builds the Godot world.
## At most one packet is being read/queued ahead of the current parse packet.
## Nothing is published by the producer. On any parser rejection the caller
## cancels and joins it BEFORE trying any original-format fallback.
# Keep at most one bounded 24-frame packet ahead; larger packets amortize
# synchronization for mature NRZ3 checkpoints.
const PACKET_TARGET := 2 * 1024 * 1024
const PACKET_FRAMES := 24

var _thread := Thread.new()
var _mutex := Mutex.new()
var _room := Semaphore.new()
var _ready := Semaphore.new()
var _cancelled := false
var _pending: Array[PackedByteArray] = []
# The following two are consumer-only. Drop a consumed slot immediately:
# a raw frame may be mutated at the already-authenticated section seam.
var _current: Array[PackedByteArray] = []
var _cursor := 0
# The codec owns the digest type and preloads this pipe. Both streams
# are used exclusively by the producer until stop_and_join returns.
# Written only by the producer; observable by caller only after join.
var decoded_frames := 0
var decoded_bytes := 0
var largest_packet := 0

func start_read(file: FileAccess, left: int, total: int, limit: int, physical: RefCounted, logical: RefCounted) -> bool:
	_room.post()
	return _thread.start(_produce.bind(file,left,total,limit,physical,logical), Thread.PRIORITY_LOW) == OK

func next_block() -> PackedByteArray:
	if _cursor == _current.size():
		_ready.wait()
		_mutex.lock()
		_current = _pending
		_pending = []
		_mutex.unlock()
		_cursor = 0
		_room.post()
	var block := _current[_cursor]
	_current[_cursor] = PackedByteArray()
	_cursor += 1
	return block

func stop_and_join() -> bool:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()
	# The producer might be asleep waiting for the parser to take a packet.
	_room.post()
	var completed: Variant = _thread.wait_to_finish()
	_current = []
	_pending = []
	return completed == true

func _publish(packet: Array[PackedByteArray]) -> void:
	_mutex.lock()
	_pending = packet
	_mutex.unlock()
	_ready.post()

# Never claim the input is complete on a truncated frame. Publish the exact
# previously valid portion of this packet, then an empty error sentinel, so
# consumed progress/callback order is identical even at malformed input.
func _reject(packet: Array[PackedByteArray]) -> bool:
	packet.append(PackedByteArray())
	_publish(packet)
	return false

func _produce(file: FileAccess, left: int, remaining: int, limit: int, physical: RefCounted, logical: RefCounted) -> bool:
	while remaining > 0:
		_room.wait()
		_mutex.lock()
		var cancelled := _cancelled
		_mutex.unlock()
		if cancelled: return false
		var packet: Array[PackedByteArray] = []
		var size := 0
		while remaining > 0 and size < PACKET_TARGET and packet.size() < PACKET_FRAMES:
			if left < 8: return _reject(packet)
			var head := file.get_buffer(8)
			if head.size() != 8: return _reject(packet)
			var count := head.decode_u32(0)
			var stored := head.decode_u32(4)
			if count <= 0 or count > limit or count > remaining or stored < 0 or stored >= count: return _reject(packet)
			var payload_size := count if stored == 0 else stored
			if payload_size > left - 8: return _reject(packet)
			left -= 8 + payload_size
			var block := file.get_buffer(payload_size)
			if block.size() != payload_size: return _reject(packet)
			if physical != null and (physical.update(head) != OK or physical.update(block) != OK): return _reject(packet)
			if stored > 0: block = block.decompress(count, FileAccess.COMPRESSION_ZSTD)
			if block.size() != count or logical.update(block) != OK: return _reject(packet)
			remaining -= count
			size += count
			decoded_frames += 1
			decoded_bytes += count
			packet.append(block)
		largest_packet = maxi(largest_packet,size)
		_publish(packet)
	return left == 0
