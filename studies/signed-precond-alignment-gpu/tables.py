"""Render the two complete measured-window appendices and norm diagnostic from sealed JSON."""
import os,json,math
from pathlib import Path
os.chdir(Path(__file__).resolve().parent)
def read(name):
    return json.loads(Path('receipts/'+name+'.json').read_text())
stats = read('analysis')['stats']
by_key = {(s['D'],s['dtype'],s['arm'],s['K']):s for s in stats}

def norm_plot():
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="524" viewBox="0 0 1080 524" role="img" aria-labelledby="title desc">',
           '<title id="title">Smooth alignment in FP32. Worst norm defects at step 128 and over the full trajectory</title>',
           '<desc id="desc">Literal Möbius boosts have defects above 100 million before returning below tolerance. Cayley, BAOAB and the radius-preserving extension stay below tolerance.</desc>',
           '<rect width="1080" height="524" fill="#fbfcfd"/>',
           '<g font-family="DejaVu Sans, sans-serif" font-size="14" fill="#182b40">']
    def txt(x,y,msg,size=14,attrs=''):
        out.append(f'<text x="{x}" y="{y}" font-size="{size}" {attrs}>{msg}</text>')
    def x(v):
        return 195+(math.log10(v)+7)*41
    txt(23,32,'An endpoint check misses the largest norm errors',23,'font-weight="bold"')
    txt(23,57,'Smooth alignment in FP32   /   maximum absolute squared-norm error   /   log scale',15)
    txt(26,90,'●  At K = 128',14,'fill="#097878"')
    txt(160,90,'◇  Peak through K = 128',14,'fill="#ac4229"')
    txt(460,90,'Dashed line marks the 10⁻⁵ limit',14)
    txt(968,90,'Peak',14,'font-weight="bold"')
    for i in [-7,-5,-3,-1,1,3,5,7,9]:
        a = x(10**i)
        style = 'stroke="#25374e" stroke-dasharray="4,4"' if i==-5 else 'stroke="#dae1ea"'
        out.append(f'<path d="M{a} 106V483" {style}/>')
        txt(a,505,f'1e{i}',13,'text-anchor="middle"')
    for d in [3,4]:
        for j,(label,arm) in enumerate([('Cayley','cayley'),('BAOAB','baoab'),('Möbius .20','mob20'),
                                        ('Möbius .40','mob40'),('Radius .40','safe40')]):
            r = by_key[d,'float32','align-'+arm,128]
            y = 129+35*j+(d-3)*192
            a,b = x(r['defect']),x(r['peak_defect'])
            txt(23,y+5,('S²' if d==3 else 'S³')+'   '+label)
            out.extend([f'<path d="M{a} {y}H{b}" stroke="#8d99a9" stroke-width="2"/>',
                        f'<path d="M{b} {y-8}l8 8 -8 8 -8 -8z" stroke="#ac4229" stroke-width="2" fill="none"/>',
                        f'<circle cx="{a}" cy="{y}" r="4" fill="#097878"/>'])
            txt(951,y+5,format(r['peak_defect'],'.2e'),14,'font-family="monospace"')
    out.extend(['<path d="M20 295H1058" stroke="#c6d3e0"/>','</g></svg>'])
    Path('norm_defects.svg').write_text('\n'.join(out)+'\n')

def header(cols):
    return ['| '+' | '.join(cols)+' |','|'+'|'.join(['---']*len(cols))+'|']
def row(v):
    return '| '+' | '.join(map(str,v))+' |'
def meta(e):
    return [e['passes'],len(e['trace']),len({p[1] for p in e['trace']}),f"{e['seconds']:.4f}",
            f"{e['nvml_avg_power_w']:.3f}",f"{e['joules']:.5f}",f"{e['energy_wh_run']:.7f}"]
def table():
    common = ['Runs','Polls','Levels','s','W','J','Wh']
    lines = ['## Appendix A · All 100 linear NVML windows','',
             'One solve covers both directions for one system. Times are medians in ms. A dagger means censored at 384. Cost there is per attempt. Levels counts distinct sampled power values. MiB columns show allocated and sampled board peaks during timing.','']
    for phase in ['calibration','test']:
        data = read(phase)
        for seed in sorted({r['seed'] for r in data['rows']}):
            lines.extend(['<details>',f'<summary>{phase.capitalize()} · seed {seed} · 20 windows</summary>',''])
            lines += header(['FP','Arm','γ','Ticks','CUDA','Wall']+common+['J/solve','Solves/J','Solves/s','MiB','Board MiB'])
            for r in data['rows']:
                if r['seed']!=seed:
                    continue
                e = r['energy']
                lines.append(row([r['dtype'][-2:],r['kind'],r['gamma'],r['worst'] if not r['censored'] else '384†',
                                  f"{r['median_cuda_ms']:.4f}",f"{e['median_wall_ms']:.4f}"]+meta(e)+
                                 [f"{e['energy_j_per_solve']:.6g}",f"{e['energy_solves_per_j']:.2f}",round(e['solves_s']),
                                  f"{e['peak_mib']:.2f}",f"{e['board_mib']:.2f}"]))
            lines.extend(['','</details>',''])
    lines.extend(['## Appendix B · All 156 spin NVML windows','',
                  'A step advances all 65,536 spins. A token includes 16 channels through the listed depth. Each window replays batch 0 from its paired initial state.',''])
    rows = read('spin')['bench']
    for d in (3,4):
        for prec in ['float64','float32']:
            lines.extend(['<details>',f'<summary>S{d-1} · FP{prec[-2:]} · 39 windows</summary>',''])
            lines += header(['Arm','K']+common+['J/step','J/token','Tokens/J','Tokens/s','MiB','Board MiB'])
            for r in sorted(rows,key=lambda r:(r['arm'],r['K'])):
                if r['D']!=d or r['dtype']!=prec:
                    continue
                e = r['energy']
                lines.append(row([r['arm'],r['K']]+meta(e)+[f"{e['energy_j_per_step']:.6g}",f"{e['energy_j_per_tok']:.6g}",
                                  f"{e['energy_tok_per_j']:.2f}",round(e['tok_s']),f"{e['peak_mib']:.2f}",f"{e['board_mib']:.2f}"]))
            lines.extend(['','</details>',''])
    lines += ['## Appendix C · Every depth decision','',
              'Each row shows the K=128 mean NLL, mean drift from K=16, peak and endpoint norm errors. Failure reasons use the exact unrounded values. A dash indicates no failed numerical gate for that precision. Plateau compares against both matched controls.','']
    for d in (3,4):
        lines.extend(['<details>',f'<summary>S{d-1} · 26 decisions</summary>',''])
        lines += header(['FP','Arm','Wrong %','NLL','Drift','Peak defect','End defect','Plateau cured','Failed gates'])
        for g in read('analysis')['gates']:
            if g['D']!=d:
                continue
            r = by_key[d,g['dtype'],g['arm'],128]
            lines.append(row([r['dtype'][-2:],r['arm'],f"{100*r['abs']['wrong'][0]:.5f}",f"{r['abs']['nll'][0]:.9g}",
                              f"{r['abs']['drift'][0]:.7g}",f"{r['peak_defect']:.5g}",f"{r['defect']:.5g}",
                              {True:'yes',False:'no',None:'—'}[g['plateau']],', '.join(g['failed']) or '—']))
        lines.extend(['','</details>',''])
    return '\n'.join(lines)

if __name__=='__main__':
    norm_plot()
    p = Path('ASTRA09_SIGNED_PRECOND_ALIGN_GPU_REPORT.md')
    if p.exists():
        marker = '<!-- generated appendices -->'
        p.write_text(p.read_text().partition(marker)[0].rstrip()+'\n\n'+marker+'\n\n'+table())
