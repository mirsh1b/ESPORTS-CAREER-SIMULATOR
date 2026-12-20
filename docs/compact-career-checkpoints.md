# Compact career checkpoints

Desktop builds use independent 1.5 Mi-character Zstandard frames for NRZ3
player rows. Other sections retain 512 Ki-character frames by default.
The optional `compact_careers` export also widens ordinary sections and
selects compression level 8 instead of 6. Indexed match pages retain their
original boundaries. NRZ3 requires a large roster and a valid observer
dictionary, which can be empty. Older plain JSON and NRZ1/2/3 saves remain
readable. The primary and backup are each self-contained.

NPC development and form producers seal individual history samples. Always
replace the full row to correct a day. Active stats and the timeline arrays
are still editable. Only the private loader converts validated JSON samples
into sealed, string-keyed dictionaries. Unknown nested data stays on the
deep-copy path. The reader joins preparation jobs even on a failed checksum.

Run `tests/career_history_storage_test.gd` for a file-only measurement with
128 profiles and 35 or 525 samples each. Snapshot bytes report the delta in
Godot static memory while the snapshot is held. Load time includes preparing
history for future saves. This fixture does not measure a calendar day.

For a **disposable** editor QA project only, its `override.cfg` can emulate the
export feature at engine startup (do not overwrite an existing user override):

```ini
[career_storage]
dense_frames=true
[compression]
formats/zstd/compression_level=8
```

Compare against the same source with no override, using the same closed input
career copied to each arm. Measure primary bytes, independent prior backup,
readability with the previous reader, read + normalization, durable exit, and
peak memory. Never compare the input slot size with a newly settled exit as an
A/B. Current sidecars are optional accelerators, not sources of career state.
