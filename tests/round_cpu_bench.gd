extends "res://tests/live_owned_cpu_factors_test.gd"

# Scripted combat is also the fallback when the native payload declines a
# round. Time play_round only. Report complete ledgers and final RNG states
# as a digest outside the timed interval, including overtime and incidents.
func _run() -> void:
	var phase:="local"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="): phase=arg.trim_prefix("--phase=")
	var elapsed:=0
	var rounds:=0
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for n in range(-1,10):
		var sim:=Live._start_engine(_fixture(Match.ROUND_BALANCE_VERSION,maxi(0,n)))
		sim.native_round_enabled=false
		var started:=Time.get_ticks_usec()
		while not sim.finished and sim.result.rounds.size()<128:
			sim.play_round()
		var duration:=Time.get_ticks_usec()-started
		if not sim.finished or sim.native_round_count!=0:
			printerr("ROUND_CPU_FAIL case=",n)
			quit(1)
			return
		if n<0: continue
		elapsed+=duration
		rounds+=sim.result.rounds.size()
		digest.update(var_to_bytes([sim.result,sim.players,sim.rng.state]))
		print("ROUND_CPU_PROGRESS phase=",phase," match=",n+1," rounds=",sim.result.rounds.size()," us=",duration)
	print("ROUND_CPU_PASS phase=",phase," rounds=",rounds," us=",elapsed," sha256=",digest.finish().hex_encode())
	quit()
