"""Single-site semantic and evidence mutations with exact diagnostic attribution."""
from pathlib import Path
import json
import sys

PATH = Path(__file__).resolve().with_name('verify_spinorflow_convergence.py')

# An edit may touch only one site. Its assigned obligation is fixed in advance.
EDITS = [
 ('rotation-sign','x*u-y*v, x*v+y*u','x*u+y*v, x*v+y*u','phase.inverse'),
 ('signed-inverse','scale(Q(1,gain),inv)','scale(gain,inv)','loxo.signed'),
 ('reverse-growth','cmul(g,scale(gain,inv))','cmul(g,inv)','loxo.reversal'),
 ('graph-bag','b[a[0]],a[b[0]]','b[a[0]],b[a[0]]','graph.order'),
 ('broken-lift','b=Q(1,2)*(1-z*z)','b=Q(1,2)*(1+z*z)','board.symbolic'),
 ('boost-shift','Q(u+t,g)','Q(u-t,g)','board.chart'),
 ('transverse','Q(2*z,1+z*z)','Q(z,1+z*z)','board.chart'),
 ('omit-g','mass = Q(g*(1+z*z),2)','mass = Q(1+z*z,2)','board.mass'),
 ('neutral-clip','return k if diagonal else','return k if False else','board.diagonal'),
 ('regularization','Q(a+b*n,1+Q(a*b,n))','Q(a+b,1+a*b)','board.noncommute'),
 ('eigenbasis','((1225,420),(420,144))','((1225,421),(421,144))','head.logorder'),
 ('linear-exp','spectral_pair(16,2)','spectral_pair(4,1)','head.exporder'),
 ('root-sign','((3,-1),(-1,3))','((3,1),(1,3))','head.whiten'),
 ('nonpositive','c = matadd(times(4,I)','c = matadd(times(2,I)','head.partition'),
 ('parallel-heads','b = matadd(I,times(Q(1,2),Z))','b = matadd(I,times(Q(1,2),X))','head.commutator'),
 ('imaginary-sign','axis=(p[0],-p[1],Q(0))','axis=(p[0],p[1],Q(0))','head.pauli'),
 ('lost-gap','ill=((1,1-gap),(1-gap,1))','ill=((1,1),(1,1))','head.gap'),
 ('xor-root','root=Q(14,9)','root=Q(13,9)','head.xorspd'),
 ('one-sided','matmul(matmul(adj,v),adj)','matmul(adj,v)','head.two'),
 ('discard-order','x*e1[0][1]+y*e2[0][1]','x*e1[0][1]+x*e2[0][1]','head.xor'),
 ('round-sum','sum(align(x) for x in items)','align(sum(items))','arena.padding'),
 ('partial-group','2*rows*up(cols,64)','2*rows*(cols//64)','pack.tail'),
 ('nibble-row','rows*up(cols*bits,8)','up(rows*cols*bits,8)','pack.tail'),
 ('missing-sphere','2*n*d*sphere','0*sphere','arena.extended'),
 ('macro-reserve','4*macro*d,u','0*macro*d,u','arena.extended'),
 ('coarse','6*macro*a','4*macro*a','arena.extended'),
 ('omit-stem','stem=align(n*channels)','stem=0','arena.extended'),
 ('readout-min','12*d+4*readout','12*d+4','arena.extended'),
 ('group-stage','arena(8*bits,2,64,2)','arena(8*bits,2,64)','arena.extended'),
 ('sum-phases','base+max(phases.values())','base+sum(phases.values())','arena.extended'),
 ('expand-heads','active = 4 if','active = h if','arena.heads'),
 ('ff-tail','2*n*(align(f)+8)','2*n*(f+8)','arena.extended'),
 ('unsafe','safe=peak<=SAFE','safe=peak<=OPT','arena.safe'),
 ('cap-overrun','cta=peak<=OPT','cta=peak<=2*OPT','arena.opt'),
 ('drop-scales','w = data+metadata','w = data','arena.strict'),
 ('share-kv','kv = 2*h*sum','kv = h*sum','arena.strict'),
 ('no-kv-pinning','full=peak+w+k*j<=OPT','full=peak+w<=OPT','arena.strict'),
 ('read-only','x = 2*k*(a+j)','x = k*(a+j)','traffic.equal'),
 ('weak-inequality','twice=(k-2)*w>x','twice=(k-2)*w>=x','traffic.equal'),
 ('four-l2','hot=live<=L2','hot=live<=4*L2','traffic.cache'),
 ('ignore-io','live = w+2*a+k*j','live = w+k*j','traffic.cache'),
 ('untied-cache','untied = live+(k-1)*w','untied = live','traffic.vram'),
 ('vram-decimal','8*2**30','8*10**9','traffic.vram'),
 ('strict-window','return 1+(2*w)//slack','return (2*w)//slack','traffic.window'),
 ('link-hidden','slack=(1-price)*w-2*(1+price)','slack=w-2*(1+0*price)','traffic.sm'),
 ('duplex-fiction','431*bytes_per_pair,3*capacity','431*bytes_per_pair,6*capacity','fabric.directed'),
 ('mean-as-peak','Q(1551,2)*bytes_per_pair','Q(2134,3)*bytes_per_pair','fabric.directed'),
 ('price-rebate','(1+price)*(a+j)','(1-price)*(a+j)','traffic.price'),
 ('cohort-change',"matched=('workload','dataset'","matched=('dataset'",'gate.unmatched'),
 ('gate-open','98*n<=100*record[k]','97*n<=100*record[k]','gate.open'),
 ('cayley-order','add(scale(unit,t),cross(b,t))','add(scale(unit,t),cross(t,b))','rotation.proper'),
 ('scale-unit','cayley(x,w,Q(1,m))','cayley(x,w,Q(1))','rotation.scaled'),
 ('field-scale','Q(25,144)*norm2(w)','Q(25,145)*norm2(w)','field.scaled'),
 ('sphere-norm','a=1+Q(norm2(p),4)','a=1+Q(norm2(p),3)','sphere.pole'),
 ('sphere-den','d=a*a+norm2(p)+2*a*s','d=a*a+norm2(p)+2*s','sphere.pole'),
 ('sphere-offset','scale(2*(a+s),p)','scale(2*(a-s),p)','sphere.pole'),
 ('no-damping','Q(r,1+DAMP*r*r)','Q(r,1)','ball.trap'),
 ('prior-trap','R = Q(19161, 20000)','R = Q(958,1000)','ball.trap'),
 ('ball-sign','d=1+2*s+a*b\n    return','d=1-2*s+a*b\n    return','ball.stress'),
 ('ball-order','scale(1-a,v)','scale(1+a,v)','ball.stress'),
 ('lax-limit','LIP = Q((1-BMAX','LIP = 2*Q((1-BMAX','ball.sharp'),
 ('wrong-reversal','x,y=axial_ball(x,-b),axial_ball(y,-b)',
                   'x,y=axial_ball(x,b),axial_ball(y,b)','ball.onestep'),
 ('feedback-gain','x,b=Q(8,133),Q(24,401)','x,b=Q(8,133),Q(23,401)','ball.feedback'),
 ('ball-defect','length(1+2*s+b,1-a)','length(1+2*s+b,1+a)','ball.identity'),
 ('sphere-defect','den=w*w+b+2*w*s','den=w*w+b-2*w*s','sphere.identity'),
 ('jac-trace','+4*r*r*bb','+4*r*r*w*w','ball.jacobian'),
 ('angular-col','t0=-2*h*(r+ell*w)','t0=-2*h*(r-ell*w)','ball.jacobian'),
 ('missing-angles','jacobian_squared(r,b*b,b*(2*z-1))','jacobian_squared(r,b*b,b*z)','ball.bernstein'),
 ('basis-weight','value*comb(j,i)','value*comb(j,i)*2','poly.corner'),
 ('normal-gain','normal = (1+DAMP*r*r)*(1+b*b)','normal = (1+DAMP*r*r)*(1+2*b*b)','ball.normal'),
 ('schur-loss','LIP**2*T*E**2+U**2','LIP**2*T*E**2-U**2','ball.bernstein'),
]


def packet_edits():
    for name in ('stack','loads','stores','registers','static','dynamic'):
        yield 'absent-'+name,lambda r,k=name:r['kernels'][1].pop(k),'gate.kernel'
    for name in ('stack','loads','stores'):
        yield 'nonzero-'+name,lambda r,k=name:r['kernels'][1].update({k:1}),'gate.spill'
    for name in ('binary','dataset','plan','reference','toolchain','results','workload'):
        yield 'foreign-'+name,lambda r,k=name:r.update({k:'e'*64}),'gate.'+name
    yield 'no-logs',lambda r:r.update(kernels=[]),'gate.coverage'
    yield 'no-split',lambda r:r['kernels'].pop(),'gate.coverage'
    yield 'duplicate',lambda r:r['kernels'][1].update(symbol='base'),'gate.symbol'
    yield 'unknown',lambda r:r['kernels'][0].update(symbol='extra'),'gate.symbol'
    yield 'wrong-log',lambda r:r['kernels'][0].update(log='b'*64),'gate.log'
    yield 'bool-zero',lambda r:r['kernels'][0].update(loads=False),'gate.resource'
    yield 'negative',lambda r:r['kernels'][0].update(stores=-1),'gate.resource'
    yield 'oversize',lambda r:r['kernels'][0].update(static=17),'gate.budget'
    yield 'no-registers',lambda r:r['kernels'][0].update(registers=0),'gate.budget'
    yield 'missing-score',lambda r:r.pop('fp32_hits'),'gate.fields'
    yield 'float-string',lambda r:r.update(fp32_hits='98'),'gate.quality'
    yield 'empty-validation',lambda r:r.update(examples=0),'gate.sample'
    yield 'wrong-size',lambda r:r.update(examples=99),'gate.sample'
    yield 'no-time',lambda r:r.update(latency_ns=0),'gate.sample'
    yield 'dishonest-score',lambda r:r.update(fp32_hits=99),'gate.binding'
    yield 'bad-fp32',lambda r:r.update(fp32_hits=97),'gate.fp32_hits'
    yield 'too-many',lambda r:r.update(fp32_hits=101),'gate.fp32_hits'
    yield 'bad-matched',lambda r:r.update(matched_hits=97),'gate.matched_hits'


def load(source):
    scope={'__name__':'isolated_mutant'}
    exec(compile(source,str(PATH),'exec'),scope)
    return scope


def suite():
    source=PATH.read_text(encoding='utf-8')
    base=load(source)
    base['verify']()
    rows=[]
    def trial(name,scope,action,target):
        try:
            action()
        except scope['Failure'] as error:
            observed=str(error)
        except Exception as error:
            observed='unexpected '+type(error).__name__+' '+str(error)
        else:
            observed='survived'
        rows.append([name,target,observed])
    for name,old,new,target in EDITS:
        if source.count(old)!=1 or new==old:
            raise ValueError('ambiguous edit '+name)
        scope=load(source.replace(old,new))
        trial(name,scope,scope['verify'],target)
    for name,edit,target in packet_edits():
        trust,record=base['fixture']()
        edit(record)
        trial(name,base,lambda:base['qualify'](trust,record),target)
    base['verify']()
    if len(set(row[0] for row in rows))!=len(rows) or len(rows)<35:
        raise ValueError('mutation coverage')
    survivors=sum(v=='survived' for _,_,v in rows)
    missed=sum(t!=v and v!='survived' for _,t,v in rows)
    return dict(total=len(rows),source_edits=len(EDITS),killed=len(rows)-survivors-missed,
                survivors=survivors,misattributed=missed,rows=rows)


def main(args):
    if args not in ([],['--json']):
        return 2
    report=suite()
    if args:
        print(json.dumps(report,sort_keys=True))
    else:
        for a,b,c in report['rows']:
            if b!=c:
                print(a,b,c)
        print('{killed}/{total} assigned kills, {survivors} survivors, {misattributed} misattributed'.format(**report))
    return int(report['total']!=report['killed'])


if __name__=='__main__':
    sys.exit(main(sys.argv[1:]))
