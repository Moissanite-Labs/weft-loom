"""Produce CPU-only exhaustive bootstrap summaries, comparison and energy tables."""
from pathlib import Path
import json, sys, csv
sys.path.insert(0,str(Path(__file__).resolve().parent))
import verify_astra09_signed_spinor as v
R = v.ROOT/'receipts'
def write_csv(name,rows):
    with (v.ROOT/name).open('w',newline='') as f:
        w = csv.DictWriter(f,fieldnames=list(rows[0]),lineterminator='\n')
        w.writeheader()
        w.writerows(rows)

def main():
    spin = v.read('receipts/spin.json')
    stats = v.summarize(spin)
    gates = v.spin_gates(stats)
    (R/'analysis.json').write_text(json.dumps(dict(stats=stats,gates=gates),sort_keys=True,
                                            allow_nan=False,separators=(',',':'))+'\n')
    paired = []
    for t in stats:
        if not t['finite']:
            continue
        for ctrl,fields in [('absolute',t['abs']),*t['vs'].items()]:
            for metric,(mean,low,high) in fields.items():
                paired.append(dict(D=t['D'],dtype=t['dtype'],arm=t['arm'],K=t['K'],control=ctrl,
                                   metric=metric,estimate=mean,lower95=low,upper95=high))
    write_csv('BOOTSTRAP.csv',paired)
    linear = [r for stage in ['calibration','test'] for r in v.read('receipts/'+stage+'.json')['rows']]
    def metered(row):
        e = row['energy']
        out = {k:x for k,x in e.items() if k not in ['trace','wall_ms']}
        out.update(samples=len(e['trace']),max_gap_ms=max((y[0]-x[0])/1.e6 for x,y in zip(e['trace'],e['trace'][1:])))
        return out
    table = []
    for r in linear:
        item = {k:x for k,x in r.items() if k not in ['energy','cuda_ms','stops_u16_zlib']}
        for k in ['matched_tick','matched_grad','true_matched_grad']:
            item.setdefault(k,'')
        item.update(metered(r))
        table.append(item)
    write_csv('LINEAR.csv',table)
    table = []
    for r in stats:
        bench = next(b for b in spin['bench'] if all(b[k]==r[k] for k in ['D','dtype','arm','K']))
        item = {k:r.get(k) for k in ['D','dtype','arm','K','finite','defect','peak_defect']}
        item.update({m:r['abs'][m][0] if r['finite'] else None for m in v.METRICS})
        item.update(metered(bench))
        table.append(item)
    write_csv('SPIN.csv',table)
    print(len(linear),len(stats),len(paired),len(gates))
if __name__=='__main__':
    main()
