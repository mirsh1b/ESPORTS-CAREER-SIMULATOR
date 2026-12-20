# Optional physical archive-directory compression

After a verified checkpoint commit, the writer can compress the disposable JSON
directory that maps retained match IDs to their independently stored archive pages.
It does not replace, delete or rewrite any data in the primary or `.bak`. The
index is still valid JSON. Its optional v2 envelope contains the exact original
v1 JSON bytes with a pre-write round trip and a read-time length and digest check.
Small or incompressible directories retain the old format. Corrupt or out-of-date
indexes remain non-authoritative; the career is loadable without them.

The writer tries compression by default from 64 KiB and requires at least
12.5% savings after encoding. Set `NR_EXPERIMENT_COMPACT_INDEX=0` for
an uncompressed control run. The new reader accepts both directory representations. Old binaries
can still load the independent primary and `.bak`; they ignore the new optional
v2 directory and use the normal fallback rather than indexed cold history reads.
Report any reduction in **index / folder** bytes separately from primary save size.
