# ESPORTS CAREER SIMULATOR: native simulation kernels

The two shipping GDExtensions use the official Godot 4.8 x86-64 ABI (`4.8.stable.official.6b1d9928d`), strict IEEE floating-point operations and the same Godot RandomNumberGenerator as the script engine.

- native_round.cpp: combat event simulation for round models 1–4, MR12/MR15 versions; purchases, captain selection, event recording, settlement, rating and save data remain authoritative in GDScript. No event is discarded. The original loop remains the fallback.
- native_core.cpp: exact party balancing, ranked interest, daily routine profiles, training motivation and attribute growth. The live injury/availability/commitment checks and common player/NPC training credit ledger remain in GDScript.
- `tools/build_native_payload.py` accepts only the pinned official Godot 4.8 ABI. It derives the exact ABI header from the supplied Godot binary and builds both modules. Native payloads are hashed and embedded as raw bytes in the pack. They are extracted and rechecked at runtime. Unsupported engine/platform or absent payload uses the regular game. Set NR_DISABLE_NATIVE=1 before launch to run the ordinary script path.
- Windows release publication requires actual Windows parity tests with the exact native payload and successful startup of the packed executable with native activation. The launcher retains the existing EXE/PCK/manifest contract.

The isolated `run.py` fixture also pins its ABI check to Godot 4.8.

Linux development (from project root):
```sh
python3 tools/build_native_payload.py --godot /path/to/godot --platform Linux
python3 tools/run_native_checks.py --godot /path/to/godot
```

Tests compare entire round events, equipment, RNG state, exact team order, daily routines including same-day mutation, attributes and credit ledgers. The native round test also asserts that no round silently fell back.

## Portable CPU optimization

The production round module uses a generic x86-64 baseline (no unconditional AVX2, no fast-math, no FP contraction). At runtime GCC/Clang x86-64 uses AVX2 for independent bounded input validation only when the CPU/OS supports it; `NR_NATIVE_FORCE_SCALAR=1` selects the exact scalar path for diagnostics. Per-round power is cached by phase and remaining utility; the clutch term is still applied after the cache. The existing trace ABI is kept in a bounded stack buffer. No new RNG calls or changed balance rules.

`tools/run_native_cpu_probe.py` compares the current module against the pinned pre-optimization native round source (Git blob 7d0581140dcd3101da67fc4dbec629a3aec67360), covering 12,000 synthetic V1–V4 rounds, RNG equality, and 4,670 invalid snapshots, with both auto and forced scalar. It supports portable, LTO, and freshly trained PGO builds. Integrated native and GDScript fallback tests also run on current game code. The Windows build uses baseline x86-64 compiler flags; the new optimization is not independently benchmarked on physical Xeon/Windows hardware. PGO and optional production `--lto` are not release defaults.

### Exact team-balancing CPU path

The production core enumerates only valid 5v5 masks, in the original ascending order, caches the fixed-party sum and keeps free-player weights in a contiguous stack array. For 32 or more candidates, AVX2 evaluates four independent masks per vector if supported by the CPU/OS. Each lane preserves the scalar addition order; strict first-minimum selection preserves ties. Smaller batches and unsupported CPUs use the scalar implementation. The existing `NR_NATIVE_FORCE_SCALAR=1` override is read at process startup/first use. No RNG or rating rule is changed. Packed operation output capacity is calculated per operation; power and growth validation use the shared bounded dispatcher.

The shipping builder remains Release `-O3 -march=x86-64 -mtune=generic -fno-fast-math -ffp-contract=off`; LTO is opt-in. The payload manifest records the optimization mode, ISA baseline and FP policy. The existing manual CPU workflow offers portable, LTO, PGO, or all variants for round parity/benchmarking; its PGO profile is trained in an isolated run, not shipped. The integrated native checks additionally exercise the same party-balance cases with forced scalar. No test or measurement is implied by these changes; require parity and representative performance measurements before promoting LTO/PGO or claiming FPS improvements.

### Allocation and dispatch follow-up

Packed compute operations 0–5 now write directly into the exact-sized Godot output array instead of a temporary vector followed by a copy. Invalid shapes are rejected before allocation; invalid rows or incomplete output return a fresh empty packed array, even when preceding rows were valid. Balance masks for all six party sizes are an immutable compile-time table (462 masks, same ascending order). Daily profile hashes reuse the exact slash/decimal prefixes; motivation hashes decimal phase digits on the stack. No changes to hash algorithm, probability formulas, or mutable NPC state. Bounded and finite AVX2 validation combine four independent vector masks per branch for spans of at least 16 doubles, then use the original vector and scalar tails; spans below four doubles bypass dispatch. The scalar path and portable release flags remain available. These are source-level optimizations; runtime parity, compiler diagnostics and speedups have not yet been measured.

### CPU follow-up: ranked hashes, scalar solver and trace validation

Ranked intent now composes DJB2 suffixes as unsigned 32-bit affine transforms, keeping exactly the same bytes and wraparound as the original hash. The fixed salts are constexpr and the date/arrival transforms are formed once per batch. Scalar team balancing visits only selected bits, in the same ascending order as the reference; the AVX2 remainder uses the same helper. No BMI instruction is required by the baseline build. The shared CPU dispatcher now caches capability selection per module and validates integer traces using ordered AVX2 comparisons and truncation with the scalar tail; the sequential event/occupancy checks remain untouched. Dictionary growth uses the same bounded input dispatcher. The existing manual trace parity check includes scalar mode and its planting-step boundary fixtures now match the current maximum of 9. None of these changes have been compiled or run yet. LTO and PGO remain opt-in pending measured results.

### Round hot path and portable payload follow-up

FACEIT skips pure planting calculations until an RNG draw is actually eligible, avoids the obsolete kit-first defuser scan for V4+ and evaluates save probability only when equipment is valuable. All draw conditions, arithmetic in eligible paths, actor ordering and event publication remain unchanged. The experimental DM kernel computes its constant lobby-size term once per slice. The shared CUDA generator maps the new integer SIMD validation to a portable host scalar predicate, rather than referencing the x86 dispatcher from generated code. The shipping Linux builder hides internal ELF symbols (entry points retain explicit default visibility), and cached/new Linux and Windows payloads must have the expected x86-64 ELF/PE machine and class headers. No change to release ISA baseline, FP flags, opt-in LTO or PGO policy. No runtime or compiler validation performed.

### Quality gate after CPU optimization

CPU and eligible CUDA FACEIT results now pass the same current-round terminal validator before the caller publishes RNG/state. The gate checks plant eligibility by model, elapsed objective timing, save eligibility/order/completeness and emergency winner restrictions. A malformed GPU candidate falls through to CPU without advancing game RNG; a malformed CPU result restores the saved RNG and falls through to GDScript. Native trace and dictionary output paths reject partial arrays after allocation failure. Existing parity fixtures cover early planting/explosions and emergency restrictions. The rules and probability formulas are unchanged; these are defensive rejection paths, not a new game model. No automated test or simulation was run for this source audit. Long-career parity and performance remain unverified.
