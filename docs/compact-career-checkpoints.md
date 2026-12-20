# Compact checkpoint candidate

The optional `compact_careers` export feature selects wider, independent NRZ3
Zstandard frames for ordinary mature-career sections and engine compression level
8 instead of 6. No new file format or native module is required. The ordinary
build is unchanged; opening a career never rewrites it. A save is still staged,
verified and atomically published; its prior backup remains a standalone file.
Archives keep their existing page boundaries and index. No number, row, ID,
field, order, date, detail or logical digest is removed or changed by framing.
The setting changes how much unchanged input can be reused between checkpoints;
it must not be enabled by default without measured load, exit and autosave costs.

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
