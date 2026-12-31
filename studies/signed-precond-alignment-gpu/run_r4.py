"""Three clean verifier processes, then independent in-memory source mutations."""
import ast, hashlib, os, subprocess, sys
from pathlib import Path
os.chdir(Path(__file__).resolve().parent)
os.environ['CUDA_VISIBLE_DEVICES']=''
p = Path('verify_astra09_signed_spinor.py')
src = p.read_text()
if any(isinstance(n,ast.Assert) for n in ast.walk(ast.parse(src))):
    sys.exit('unsafe assert')
outputs = []
for i,mode in enumerate(('-I -B','-I -O -B','-I -B -W error'),1):
    proc = subprocess.run([sys.executable,*mode.split(),str(p)],capture_output=True,timeout=120)
    Path(f'receipts/r4_{i}.stdout').write_bytes(proc.stdout)
    Path(f'receipts/r4_{i}.stderr').write_bytes(proc.stderr)
    print(mode,'exit',proc.returncode,'stdout',len(proc.stdout),'stderr',len(proc.stderr),
          'sha256',hashlib.sha256(proc.stdout).hexdigest(),flush=True)
    if proc.returncode or proc.stderr or not proc.stdout.endswith(b'PASS ASTRA-9 receipt verification\n'):
        sys.exit('failed '+mode)
    outputs.append(proc.stdout)
if len(set(outputs))!=1:
    sys.exit('parity')
edits = [
    ('add(eye(4),J,-g)','add(eye(4),J,g)','skew transpose'),
    ('==mm(tr(k),tr(b))','==mm(tr(b),tr(k))','generator order'),
    ('f==response(tr(k),tr(b),n)','f==response(tr(k),b,n)','truncated transpose'),
    ('f==response(tr(k),b,n))','f==response(tr(k),tr(b),n))','written integral witness'),
    ('mm(w,inv(mm(tr(k),w)))','mm(inv(mm(tr(k),w)),w)','limiting inverse'),
    ('mm(tr(l),tr(l))','mm(tr(l),l)','center vs decay'),
    ('mm(y,tr(x)),dk','mm(x,tr(y)),dk','full implicit VJP'),
    ('4*(1-q)*(1+t)*t','4*(1-q)*(1-t)*t','off-sphere identity'),
    ('s[a]*field[b]-s[b]*field[a]','s[a]*field[b]+s[b]*field[a]','Gram'),
    ('area+min(z,0)**2','area+max(z,0)**2','Rplus'),
    ('grad = ax(mul(2,s),e,-2*max(t,0))','grad = ax(mul(2,s),e,-2*t)','Rplus tangent'),
    ('dot(h,h)/(1+Q(1,10**12))','dot(tangent,tangent)/(1+Q(1,10**12))','plateau and tilt'),
    ('1/den,ax(mul(1-q,s)','1/den,ax(mul(1+q,s)','boost'),
    ('2/(1+z),ax(u,s,-z)','2/(1-z),ax(u,s,-z)','tangent continuation'),
    ('a = dot(v,v)/(4*ss)','a = dot(v,v)/4','radius preservation'),
    ('(y*c-x*d)/p','(x*d-y*c)/p','chart')]
for old,new,label in edits:
    if src.count(old)!=1:
        sys.exit('stale edit '+label)
    ns = dict(__name__='mutation',__file__=str(p.resolve()))
    exec(compile(src.replace(old,new),str(p),'exec',optimize=1),ns)
    try:
        ns['algebra']()
    except ValueError as exc:
        if str(exc)!=label:
            raise
        print('Rejected',label)
    else:
        sys.exit('survived '+label)
print('R4 PASS, 16/16 source mutations rejected')
