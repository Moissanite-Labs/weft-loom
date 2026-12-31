"""Independent CPU simulation. Calibration and scoring rows never overlap."""
from fractions import Fraction
from pathlib import Path
from statistics import mean,stdev
import sys

import numpy as np

ROOT=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT))
from analysis import seal,write_json,verdict


def cell(rng,width,h,r):
    shape=(2048,width)
    def draw():
        return rng.standard_normal(shape)
    def noise():
        return draw()/np.sqrt(r)
    calibration=h*draw()+noise()
    blank=noise()
    blank2=np.square(blank).mean()
    # Estimate latent power by correcting the excess signal moment only.
    signal2=float(np.mean((calibration**2-blank2)/h**2))
    lam=float(blank2)/max(signal2,1e-12)
    x=draw()
    y=h*x+noise()
    rules={'unregularized':0,'fixed':float(Fraction(1,25)),'affine':float(Fraction(27,25)),
           'oracle':1/r,'blind':lam}
    mse={k:float(np.mean((y*h/(h**2+v)-x)**2)) for k,v in rules.items()}
    return dict(mse=mse,lambda_hat=lam,noise_hat=float(blank2))


def main():
    plan,digest=seal()
    cfg=plan['deconvolution']
    stats={}
    for seed in cfg['seeds']:
        rng=np.random.default_rng(seed)
        for width in cfg['widths']:
            for name in cfg['H']:
                h=(np.ones(width) if name=='identity' else np.tile([.5,2.],width//2))
                for r in cfg['snr_power']:
                    key=f'{name}/{width}/{r}'
                    row=stats.setdefault(key,dict(H=name,D=width,snr=r,runs=[]))
                    row['runs'].append(dict(seed=seed,**cell(rng,width,h,r)))
    gates={}
    for key,row in stats.items():
        runs=row['runs']
        row['lambda_mean']=mean(run['lambda_hat'] for run in runs)
        m=row['mean']={k:mean(run['mse'][k] for run in runs) for k in runs[0]['mse']}
        row['sd']={k:stdev(run['mse'][k] for run in runs) for k in m}
        row['relative']=m['blind']/m['oracle']
        row['improvement']=m['affine']/m['blind']
        gates[key+'/vs_oracle']=row['relative']<=1.15
        if row['snr'] in (.1,1000):
            gates[key+'/vs_affine']=row['improvement']>=(10 if row['snr']==1000 else 1)
    out=dict(prereg_sha256=digest,cells=stats,gates=gates,verdict=verdict(gates,gates))
    folder=ROOT/'results'
    folder.mkdir(exist_ok=True)
    write_json(folder/'deconvolution.json',out)
    print(out['verdict'],max(a['relative'] for a in stats.values()))


if __name__=='__main__':
    main()
