"""CPU only. Check immutable prior-study inputs and select disjoint byte windows."""
import hashlib, json, random, os
from pathlib import Path
ROOT=Path(__file__).resolve().parent
A6=Path(os.environ.get('PRIOR_STUDY_DIR',str(ROOT.parent/'prior-study-inputs')))
H=Path.home()
def need(ok,why):
    if not ok:
        raise ValueError(why)
def filehash(p):
    with Path(p).open('rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()
def encode(x):
    return json.dumps(x,sort_keys=True,allow_nan=False,separators=(',',':')).encode()
def digest(x):
    return hashlib.sha256(encode(x)).hexdigest()
def read(p):
    return json.loads(Path(p).read_bytes())
def write(p,x):
    p=Path(p)
    tmp=p.with_suffix(p.suffix+'.tmp')
    with tmp.open('wb') as f:
        f.write(encode(x)+b'\n')
        f.flush()
        os.fsync(f.fileno())
    tmp.replace(p)
def lineage(name):
    return read(A6/'plans'/(name+'.json'))
def inputs(full=True):
    pins=dict((line.split()[1],line.split()[0]) for line in (A6/'SHA256SUMS').read_text().splitlines())
    sources=read(A6/'plans/sources.json')
    local=['plans/sources.json','kernel/runtime.py']
    external=sources['pins'].copy()
    for r in sources['lineages']:
        name=r['name']
        local += ['plans/'+name+'.json','receipts/'+name+'_cold.json']
        external.update(r['files'])
        p=lineage(name)
        study=p.pop('study')
        need(digest(p)==study==r['study'] and pins[local[-2]]==r['plan_sha256'],'study')
        w=p['windows']
        for tag,sl in [('train',w[:48]),('validation',w[48:56]),('test',w[56:])]:
            need(digest(sl)==r['split_digests'][tag] and all(i['split']==tag and len(i['ids'])==64 for i in sl),'splits')
        need(len(w)==64,'length')
    for k in local:
        need(filehash(A6/k)==pins[k],k)
    need(pins['plans/sources.json']=='d67160dae19da22d9fdb5fb47768f8e19980f840cfac28bcce79785612febd73','source pin')
    if full:
        for k,v in external.items():
            need(filehash(H/k)==v,k)
    return dict(external=external,prior_study={k:pins[k] for k in local})
def prepare():
    import pyarrow.parquet as pq
    manifest=inputs()
    out={}
    for name,counts in [('wiki',[2048,128,256]),('python',[128,16,64])]:
        seen=set()
        for split,count in zip(['train','validation','test'],counts):
            f=next(f for f in lineage(name)['files'] if Path(f).name.startswith(split+'-'))
            col='text' if name=='wiki' else 'code'
            rows=pq.read_table(H/f,columns=[col])[col].to_pylist()
            order=list(range(len(rows)))
            rng=random.Random('study-'+name+'-'+split)
            rng.shuffle(order)
            selected=[]
            for i in order:
                s=(rows[i] or '').encode()
                if len(s)<65:
                    continue
                j=rng.randrange(len(s)-64)
                snippet=s[j:j+65]
                if snippet[:64] in seen or snippet[1:] in seen or s in seen:
                    continue
                seen.update((snippet[:64],snippet[1:],s))
                selected.append([i,j,snippet.hex()])
                if len(selected)==count:
                    break
            need(len(selected)==count,(name,split,len(selected)))
            out[name+'_'+split]=selected
    for length in (128,256):
        rng=random.Random('wiki-extra-'+str(length))
        f=next(f for f in lineage('wiki')['files'] if Path(f).name.startswith('test-'))
        rows=pq.read_table(H/f,columns=['text'])['text'].to_pylist()
        used={i for tag,items in out.items() if tag.startswith('wiki_test') for i,_,_ in items}
        known={bytes.fromhex(x) for tag,items in out.items() if tag.startswith('wiki_') for _,_,x in items}
        order=list(range(len(rows)))
        rng.shuffle(order)
        extras=[]
        for i in order:
            s=rows[i].encode()
            if i in used or len(s)<length+1:
                continue
            j=rng.randrange(len(s)-length)
            chunk=s[j:j+length+1]
            if any(chunk[k:k+65] in known for k in range(len(chunk)-64)):
                continue
            extras.append([i,j,chunk.hex()])
            if len(extras)==64:
                break
        need(len(extras)==64,'long windows')
        out['wiki_test'+str(length)]=extras
    write(ROOT/'windows.json',out)
    print('verified',len(manifest['external']),'files, windows',filehash(ROOT/'windows.json'))
if __name__=='__main__':
    prepare()
