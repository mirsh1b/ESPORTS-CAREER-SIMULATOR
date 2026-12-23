#!/usr/bin/env python3
"""Generate the optional wave engine from the exact current CPU engine.
No simulation, no tests. If the round structure changes, fail closed.
"""
import argparse
import hashlib
import json
from pathlib import Path

SIGNATURE = "func play_round(tactic: String = \"AUTO_META\", buy_mode: String = \"AUTO\") -> Dictionary:\n"
CUT = "\tvar planted := false\n"
END = "\treturn entry\n"
NATIVE = "\tif native_round_enabled and NativeRound.available():\n\t\tif _native_round==null: _native_round=NativeRound.new()\n\t\ttrace = _native_round.run(self,ct_team,tactic,enemy_tactic,emergency,captain,site)\n"
WRAPPERS = "func prepare_cuda_round() -> Dictionary:\n\tif not _cuda_pending.is_empty() or not CudaWave.npc_only(result.get(\"scoreboard\",[])): return {}\n\t_cuda_pending=_prepare_cuda_round_impl(\"AUTO_META\",\"AUTO\")\n\tif _cuda_pending.is_empty(): return {}\n\treturn {\"input\":_cuda_pending[\"input\"],\"state\":_cuda_pending[\"state\"]}\n\nfunc complete_cuda_round(candidate: Dictionary={}) -> Dictionary:\n\tif _cuda_pending.is_empty(): return {}\n\tvar prepared:=_cuda_pending\n\t_cuda_pending={}\n\treturn _complete_cuda_round_impl(prepared,candidate,true)\n\nfunc play_round(tactic: String = \"AUTO_META\", buy_mode: String = \"AUTO\") -> Dictionary:\n\tif not _cuda_pending.is_empty(): return {}\n\tvar prepared:=_prepare_cuda_round_impl(tactic,buy_mode)\n\tif prepared.is_empty(): return {}\n\treturn _complete_cuda_round_impl(prepared,{},false)\n\nfunc _prepare_cuda_round_impl(tactic: String,buy_mode: String) -> Dictionary:\n"
PREP_TAIL = "\tvar native_input:=PackedFloat64Array()\n\tif native_round_enabled and NativeRound.available():\n\t\tif _native_round==null: _native_round=NativeRound.new()\n\t\tnative_input=_native_round.prepare_input(self,ct_team,tactic,enemy_tactic,emergency,captain,site)\n\treturn {\"index\":index,\"our_ct\":our_ct,\"ct_team\":ct_team,\"t_team\":t_team,\"pistol\":pistol,\"enemy_tactic\":enemy_tactic,\"budgets\":budgets,\"plans\":plans,\"emergency\":emergency,\"buys\":buys,\"events\":events,\"deltas\":deltas,\"alive\":alive,\"team_rifles\":team_rifles,\"captain\":captain,\"site\":site,\"tactic\":tactic,\"buy_mode\":buy_mode,\"input\":native_input,\"state\":rng.state}\n"
COMPLETE = "\nfunc _complete_cuda_round_impl(prepared: Dictionary,_wave_candidate: Dictionary,capture: bool) -> Dictionary:\n\tif int(prepared[\"index\"])!=result[\"rounds\"].size() or int(prepared[\"state\"])!=rng.state: return {}\n\tvar index: int=prepared[\"index\"]\n\tvar our_ct: bool=prepared[\"our_ct\"]\n\tvar ct_team: int=prepared[\"ct_team\"]\n\tvar t_team: int=prepared[\"t_team\"]\n\tvar pistol: bool=prepared[\"pistol\"]\n\tvar enemy_tactic: String=prepared[\"enemy_tactic\"]\n\tvar budgets: Array=prepared[\"budgets\"]\n\tvar plans: Array[String]=prepared[\"plans\"]\n\tvar emergency: bool=prepared[\"emergency\"]\n\tvar buys: Array=prepared[\"buys\"]\n\tvar events: Array=prepared[\"events\"]\n\tvar deltas: Array[Dictionary]=prepared[\"deltas\"]\n\tvar alive: Array=prepared[\"alive\"]\n\tvar team_rifles: Array[int]=prepared[\"team_rifles\"]\n\tvar captain: Array[float]=prepared[\"captain\"]\n\tvar site: String=prepared[\"site\"]\n\tvar tactic: String=prepared[\"tactic\"]\n\tvar buy_mode: String=prepared[\"buy_mode\"]\n"
GPU = "\tvar data: PackedFloat64Array=prepared[\"input\"]\n\tvar state: int=prepared[\"state\"]\n\tvar observation: Dictionary={}\n\tif not data.is_empty():\n\t\tif not _wave_candidate.is_empty():\n\t\t\tvar gpu_trace: PackedFloat64Array=_wave_candidate[\"trace\"]\n\t\t\tif NativeRound._current_round_valid(gpu_trace,ct_team,int(round_balance_model),emergency,int(decider_team)):\n\t\t\t\ttrace=gpu_trace\n\t\t\t\trng.state=int(_wave_candidate[\"state\"])\n\t\t\telse:\n\t\t\t\tCudaWave.reject(CudaWave.FACEIT)\n\t\tif trace.is_empty():\n\t\t\tvar started:=Time.get_ticks_usec()\n\t\t\ttrace=_native_round.run_prepared(self,data,ct_team,emergency,false)\n\t\t\tif capture and not trace.is_empty():\n\t\t\t\tobservation={\"input\":data,\"state\":state,\"trace\":trace,\"next\":rng.state,\"cpu_us\":Time.get_ticks_usec()-started}\n"

def generate(source: str) -> str:
    # Normalize only parser input. The manifest still hashes original bytes.
    source = source.replace("\r\n", "\n")
    # Preserve the shared combat base in the generated engine. Only these
    # audited layouts expose the state expected by the wave adapter.
    header = source.partition("\n")[0]
    if (header not in ('extends RefCounted', 'extends "res://scripts/match_simulator/combat.gd"')
            or source.count(SIGNATURE) != 1 or "\nclass_name " in source):
        raise ValueError("Unsupported match engine structure")
    start = source.index(SIGNATURE)
    cut = source.index(CUT, start)
    end = source.index(END, cut) + len(END)
    if source.find("\nfunc ", start + len(SIGNATURE)) < end:
        raise ValueError("Round split crossed function boundary")
    body = source[cut:end]
    if body.count(NATIVE) != 1:
        raise ValueError("Native dispatch changed; review wave adapter")
    prefix = source[start + len(SIGNATURE):cut]
    if not all(name in prefix for name in ["index","our_ct","ct_team","t_team","pistol","enemy_tactic","budgets","plans","emergency","buys","events","deltas","alive","team_rifles","captain","site","tactic","buy_mode"]):
        raise ValueError("Round locals changed; review wave adapter")
    body = body.replace(NATIVE, GPU, 1)
    body = body[:-len(END)] + '\treturn {"entry":entry,"observation":observation} if capture else entry\n'
    replacement = WRAPPERS + prefix + PREP_TAIL + COMPLETE + body
    result = source[:start] + replacement + source[end:]
    return result.replace(header + "\n", header + '\nconst CudaWave = preload("res://scripts/cuda_hybrid.gd")\nvar _cuda_pending: Dictionary={}\n', 1)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, required=True)
    args = parser.parse_args()
    root = args.project.resolve()
    source = root / "scripts/match_simulator.gd"
    raw = source.read_bytes()
    text = generate(raw.decode("utf-8"))
    target = root / "generated/cuda_runtime"
    target.mkdir(parents=True, exist_ok=True)
    out = target / "match_simulator_wave.gd"
    out.write_text(text, encoding="utf-8", newline="\n")
    (target / "wave_manifest.json").write_text(json.dumps({"source_sha256": hashlib.sha256(raw).hexdigest(), "wave_sha256": hashlib.sha256(out.read_bytes()).hexdigest()}, indent=2)+"\n", encoding="utf-8")

if __name__ == "__main__":
    main()
