from pathlib import Path
import hashlib,json,re,stat,sys

MODE=sys.argv[1]
P=Path(sys.argv[2])
M=json.loads((P/'manifest.json').read_text())
DIR=Path(sys.argv[3])
SHAPE=M['scenario_requirements']
DIGESTS=('input_sha256','input_state_sha256','event_fingerprint_sha256','after_state_sha256','save_sha256','decoded_sha256','annual_state_sha256')
EXACT=('input_sha256','input_state_sha256','start','end','steps','event_fingerprint_sha256','after_state_sha256','after_roots',
       'save_sha256','decoded_sha256','next_rng','checkpoint_refused_during_pending','save_roundtrip','population',
       'wallet_before','wallet_after','coach_tier_after','monthly_aim_archives','monthly_faceit_archives',
       'monthly_faceit_global_archives','annual_archives','annual_state_sha256','annual_open_event_counts')
assert len(EXACT)==23

def h(f):
    assert f.is_file() and not f.is_symlink(),f.name
    return hashlib.sha256(f.read_bytes()).hexdigest()

def is_digest(value):
    return isinstance(value,str) and re.fullmatch(r'[0-9a-f]{64}',value) is not None

def read_case(folder,case):
    p=folder/f'{case}.json'
    assert p.is_file() and not p.is_symlink() and 0<p.stat().st_size<1048576,p.name
    d=json.loads(p.read_bytes())
    for k,value in SHAPE[case].items(): assert d[k]==value,(case,k)
    for k in DIGESTS: assert is_digest(d[k]),(case,k)
    assert d['valid'] is True and d['save_roundtrip'] is True and d['checkpoint_refused_during_pending'] is True,case
    assert len(d['steps'])==14 and d['steps']==list(range(d['start']+3,d['end']+1,3)),case
    assert len(d['next_rng'])==3 and all(isinstance(v,int) for v in d['next_rng']),case
    assert isinstance(d['after_roots'],dict) and len(d['after_roots'])>=80 and all(is_digest(v) for v in d['after_roots'].values()),case
    assert d['phase']==case,case
    assert h(folder/f'{case}.input')==d['input_sha256'],f'input receipt mismatch: {case}'
    assert h(folder/f'{case}.slot')==d['save_sha256'],f'save receipt mismatch: {case}'
    return d

def frozen_hashes(abs_path):
    p=Path(abs_path)
    assert p.is_file() and not p.is_symlink() and p.stat().st_size<8192
    body=json.loads(p.read_bytes())
    assert body['kind']=='same-GitHub-job stock, fresh generation exactly once'
    hashes=body['cases']
    assert set(hashes)==set(SHAPE)
    assert all(is_digest(v['input_sha256']) for v in hashes.values())
    return hashes

if MODE=='verify-overlay':
    phase=sys.argv[4]
    variant=sys.argv[5]
    assert phase in ('profile','replay') and variant in ('A','B')
    for rel,expected in M['diagnostic_file_hashes'][phase].items():
        assert h(DIR/rel)==expected,rel
    assert h(DIR/M['production_file'])==M['production_postimage_sha256' if variant=='B' else 'production_preimage_sha256']
elif MODE=='freeze':
    dest=Path(sys.argv[4])
    cases={}
    for case in SHAPE:
        d=read_case(DIR,case)
        p=DIR/f'{case}.input'
        p.chmod(stat.S_IRUSR)
        cases[case]={'input_sha256':d['input_sha256'],'input_state_sha256':d['input_state_sha256']}
        print('FROZEN new stock',case,d['input_sha256'],d['input_state_sha256'])
    with dest.open('x') as out:
        json.dump({'kind':'same-GitHub-job stock, fresh generation exactly once','cases':cases},out,sort_keys=True,indent=2)
        out.write('\n')
elif MODE=='verify-copy':
    fixed=frozen_hashes(sys.argv[4])
    for case,signature in fixed.items():
        p=DIR/f'{case}.input'
        assert h(p)==signature['input_sha256'],f'mutated same-host input: {case}'
        p.chmod(stat.S_IRUSR)
elif MODE=='verify-replay':
    fixed=frozen_hashes(sys.argv[4])
    ref=Path(sys.argv[5])
    label=sys.argv[6]
    assert label in ('A1','B1','B2','A2')
    for case,fresh in fixed.items():
        observed=read_case(DIR,case)
        expected=read_case(ref,case)
        assert observed['input_sha256']==fresh['input_sha256'] and observed['input_state_sha256']==fresh['input_state_sha256'],case
        assert observed['parity'] is True and not observed['baseline_differences'],case
        changed=[k for k in EXACT if observed[k]!=expected[k]]
        assert not changed,(case,changed)
        print('PAIRED EXACT',label,case,'ref='+('fresh-stock-prep' if label=='A1' else 'fresh-same-host-A1'),
              observed['input_sha256'],observed['after_state_sha256'],observed['save_sha256'])
elif MODE=='reports-only':
    allowed=('.stdout','.stderr','.json','.txt','.log','.elapsed')
    for f in DIR.rglob('*'):
        if f.is_file():
            assert not f.is_symlink() and f.suffix in allowed and f.stat().st_size<=1048576,f.name
            assert not any(token in f.name for token in ('save','input','slot','userdata')),f.name
else:
    raise SystemExit('Unknown fixed check mode')
