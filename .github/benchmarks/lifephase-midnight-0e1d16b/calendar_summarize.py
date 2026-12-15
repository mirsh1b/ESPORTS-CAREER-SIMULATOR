from pathlib import Path
import json,statistics,sys

base=Path(sys.argv[1])/'results'
matrix={}
keys=('input_sha256','input_state_sha256','start','end','steps','event_fingerprint_sha256',
      'after_state_sha256','after_roots','save_sha256','decoded_sha256','next_rng',
      'checkpoint_refused_during_pending','save_roundtrip','population',
      'wallet_before','wallet_after','coach_tier_after','monthly_aim_archives',
      'monthly_faceit_archives','monthly_faceit_global_archives','annual_archives',
      'annual_state_sha256','annual_open_event_counts')
for name in ('weekly_boundary','annual_boundary'):
    rows={label:json.loads((base/label/'record'/f'{name}.json').read_text()) for label in ('A1','B1','B2','A2')}
    for label,row in rows.items():
        differences=[k for k in keys if row[k]!=rows['A1'][k]]
        assert not differences,(name,label,differences)
    data={}
    for label,r in rows.items():
        l=r['life_loop_detail']
        data[label]={
          'planner_wall_ms': round(r['metrics']['runtime_s']*1000,3),
          'midnight_ms': r['production_profile']['midnight_us']/1000,
          'p95_headless_gap_ms': r['metrics']['p95_gap_ms'],
          'max_headless_gap_ms': r['metrics']['max_gap_ms'],
          'frames_over_33ms': r['metrics']['over_33_ms'],
          'save_drain_decode_ms': r['metrics']['save_drain_decode_ms'],
          'population_wall_ms': l['wall_us']/1000,
          'population_await_wall_ms': l['await_wall_us']/1000,
          'population_nonawait_wall_ms': l['non_await_wall_us']/1000,
          'population_wait_count': l['waits'],
          'life_phase_sample_ms':l['sample_us'][l['sample_order'].index('life_phase')]/1000,
        }
    gathered={}
    for key in data['A1']:
        a=[data[label][key] for label in ('A1','A2')]
        b=[data[label][key] for label in ('B1','B2')]
        u,v=statistics.median(a),statistics.median(b)
        gathered[key]={'stock':a,'candidate':b,'stock_median':u,'candidate_median':v,
          'change_percent':round(100*(v-u)/u,3) if u else None,
          'separate_ranges': max(b)<min(a) or max(a)<min(b)}
    matrix[name]={'semantic_keys_equal':len(keys),'timing':gathered,'observed':data}
    print('CALENDAR_ABBA_TIMING',name,json.dumps(gathered,separators=(',',':'),sort_keys=True))
(base/'aggregate.json').write_text(json.dumps(matrix,sort_keys=True,indent=2)+'\n')
print('CALENDAR_ABBA_PASS 8/8 strict exact replay parity; timing recorded independently')
