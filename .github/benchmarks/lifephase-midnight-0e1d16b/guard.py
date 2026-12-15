from pathlib import Path
import hashlib,json,os,sys

MODE=sys.argv[1]
P=Path(sys.argv[2])
M=json.loads((P/'manifest.json').read_text())
DIR=Path(sys.argv[3])
def h(f):
    return hashlib.sha256(f.read_bytes()).hexdigest()

if MODE=='verify-overlay':
    phase=sys.argv[4]
    variant=sys.argv[5]
    assert phase in ('profile','replay') and variant in ('A','B')
    for rel,expected in M['diagnostic_file_hashes'][phase].items():
        assert h(DIR/rel)==expected,rel
    assert h(DIR/M['production_file'])==M['production_postimage_sha256' if variant=='B' else 'production_preimage_sha256']
elif MODE in ('verify-stock','verify-replay'):
    for fixture,expected in M['expected_stock_references'].items():
        assert h(DIR/(fixture+'.input'))==expected['input_sha256'],f'frozen fixture mismatch: {fixture}'
        result=json.loads((DIR/(fixture+'.json')).read_text())
        differences=[name for name,value in expected['after'].items() if result.get(name)!=value]
        assert not differences,(fixture,differences)
        assert result.get('valid') and result.get('save_roundtrip') and result.get('checkpoint_refused_during_pending'),fixture
        assert h(DIR/(fixture+'.slot'))==result['save_sha256']
        assert result['population']==M['synthetic_population'] and len(result['steps'])==14
        assert result['steps']==list(range(result['start']+3,result['end']+1,3))
        if MODE=='verify-replay':
            assert result['parity'] and not result['baseline_differences']
        print('EXACT',MODE,fixture,result['input_sha256'],result['after_state_sha256'],result['save_sha256'])
elif MODE=='reports-only':
    allowed=('.stdout','.stderr','.json','.txt','.log','.elapsed')
    for f in DIR.rglob('*'):
        if f.is_file():
            assert not f.is_symlink() and f.suffix in allowed and f.stat().st_size<=1048576,f.name
            assert not any(token in f.name for token in ('save','input','slot','userdata')),f.name
else:
    raise SystemExit('Unknown fixed check mode')
