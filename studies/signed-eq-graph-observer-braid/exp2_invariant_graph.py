"""Mixed causal language and typed sparse query layer, with per-pair witnesses."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from inputs import need,read,digest
from graph_fixture import TASKS,SERIAL,DEPTHS,PRODUCT,corpus
from nvml_meter import run,torch,cleanup
from torch import nn
from torch.nn import functional as F
ARMS=('Neural','SurfaceRouter','InvariantGraphLayer','BagPool')

def execute(ids,group):
    # The parser consumes the token stream alone. Every batch is type homogeneous.
    cue=int(ids[0,0])
    s,t=ids[:,1]-260,ids[:,2]-260
    body=ids[:,3:-1]
    triples=body[body>=260].reshape(len(ids),-1,3)
    u,v,w=triples.unbind(-1)
    u,v,w=u-260,v-260,w-340
    good=((ids[:,0]==cue)&(ids[:,-1]==600)&(s>=0)&(t>=0)&(s<66)&(t<66)
          &((u>=0)&(v>=0)&(u<66)&(v<66)&(w>=0)&(w<=255)).all(1))
    n=len(ids)
    row=torch.arange(n,device=ids.device)
    if cue==258:
        # Unique directed word chain. Follow successors, then independently
        # verify the accumulated permutation by consuming the inverse word.
        nxt=ids.new_full((n,66),-1).scatter_(1,u,v)
        label=ids.new_zeros(n,66).scatter_(1,u,w)
        seen=ids.new_zeros(n,66)
        cur=s
        p=torch.zeros_like(s)
        history=[]
        for _ in range(u.size(1)):
            good=good&(cur>=0)&(seen[row,cur]==0)
            seen[row,cur]=1
            k=label[row,cur]
            history.append(k)
            p=group[0][p,k]
            cur=nxt[row,cur]
        good=good&(cur==t)&(seen.gather(1,u)==1).all(1)
        check=p
        for k in reversed(history):
            check=group[0][check,group[1][k]]
        return p,good&(check==0)
    need(cue in (256,257),'unknown query type')
    if cue==256:
        w=torch.ones_like(w)
    # Sparse COO min-plus propagation. Shortest distances serve as dual
    # potentials, tight incoming edges certify primal paths by descent.
    inf=1000000
    dist=ids.new_full((n,66),inf)
    dist[row,s]=0
    for _ in range(u.size(1)):
        proposal=dist.gather(1,u)+w
        dist.scatter_reduce_(1,v,proposal,'amin',include_self=True)
    bound=dist.gather(1,u)+w
    dest=dist.gather(1,v)
    tight=ids.new_zeros(dist.shape).scatter_reduce_(1,v,(bound==dest).long(),'amax')
    tight[row,s]=1
    good=good&(w>0).all(1)&(dest<=bound).all(1)&((dist==inf)|(tight==1)).all(1)&(dist[row,s]==0)
    value=dist[row,t]
    return ((value<inf).long() if cue==256 else value),good

class Attention(nn.Module):
    def __init__(self):
        super().__init__()
        self.norm=nn.LayerNorm(64)
        self.inp=nn.Linear(64,192)
        self.out=nn.Linear(64,64)
        self.ff=nn.Sequential(nn.LayerNorm(64),nn.Linear(64,128),nn.GELU(),nn.Linear(128,64))
    def forward(self,x):
        n,t,_=x.shape
        q,k,v=self.inp(self.norm(x)).view(n,t,3,4,16).permute(2,0,3,1,4).unbind()
        y=F.scaled_dot_product_attention(q,k,v,is_causal=True)
        x=x+self.out(y.transpose(1,2).reshape_as(x))
        return x+self.ff(x)

class Hybrid(nn.Module):
    def __init__(self):
        super().__init__()
        self.embedding=nn.Embedding(601,64)
        self.pos=nn.Parameter(torch.randn(270,64)*.02)
        self.layers=nn.Sequential(Attention(),Attention(),nn.LayerNorm(64))
        self.readout=nn.Linear(64,256)
        self.bag=nn.Embedding(601,64)
        self.pool=nn.Sequential(nn.LayerNorm(64),nn.Linear(64,256))
        table=torch.tensor(PRODUCT,device='cuda')
        self.group=table,(table==0).long().argmax(1)
    def neural(self,ids,lm):
        h=self.layers(self.embedding(ids)+self.pos[:ids.size(1)])
        return self.readout(h[:,1:] if lm else h[:,-1])
    def bagged(self,ids,lm):
        if lm:
            x=self.bag(ids).cumsum(1)
            return self.pool((x/torch.arange(1,x.size(1)+1,device=ids.device)[None,:,None])[:,1:])
        counts=F.one_hot(ids,601).sum(1)
        return self.pool((counts.float()@self.bag.weight)/ids.size(1))
    def forward(self,ids,arm,text=False):
        if arm=='BagPool':
            return self.bagged(ids,text),None
        if arm=='Neural':
            return self.neural(ids,text),None
        if bool((ids[:,0]==259).all()):
            return self.neural(ids,True),None
        # The surface router recognizes canonical source zero and sorted triples.
        logits=self.neural(ids,False)
        if arm=='SurfaceRouter':
            if (ids.size(1)-4)%3 or bool((ids[:,3:-1]<260).any()):
                return logits,None
            edges=ids[:,3:-1].reshape(len(ids),-1,3)
            code=edges[:,:,0]*1024+edges[:,:,1]
            route=(ids[:,1]==260)&(code[:,1:]>=code[:,:-1]).all(1)
        else:
            route=torch.ones(len(ids),device=ids.device,dtype=torch.bool)
        answer,verified=execute(ids,self.group)
        need(bool(verified.all()),'invalid certificate')
        # Bounded learned residual plus reserved answer coordinates.
        residual=logits.tanh()+2*F.one_hot(answer,256).float()
        return torch.where(route[:,None],residual,logits),route&verified

def text_batch(windows,split):
    rows=[list(bytes.fromhex(x)) for tag in ('wiki','python') for _,_,x in windows[tag+'_'+split]]
    y=torch.tensor(rows,device='cuda')
    return F.pad(y[:,:-1],(1,0),value=259),y[:,1:],rows

def setup(seed,windows):
    x,y,_=text_batch(windows,'train')
    xt,yt,text=text_batch(windows,'test')
    batches=[]
    tests=[]
    for h in DEPTHS:
        for task in TASKS:
            rows,tr,gold,pin=corpus(seed,h,task,text)
            batches.append((torch.tensor(rows['train'],device='cuda'),torch.tensor(tr,device='cuda')))
            for mode in SERIAL:
                tests.append((dict(h=h,task=task,serialization=mode,gold=gold,fixture=pin),
                              torch.tensor(rows[mode],device='cuda')))
    return x,y,xt,yt,batches,tests

def train(model,x,y,batches):
    opt=torch.optim.AdamW(model.parameters(),lr=.002,fused=True,weight_decay=.01)
    losses=[]
    for step in range(144):
        ids,labels=batches[step%12]
        q=torch.randperm(64,device='cuda')[:16]
        i=torch.randint(len(x),(16,),device='cuda')
        loss=0
        for arm in ('Neural','BagPool'):
            pred=model(ids[q],arm)[0]
            lm=model(x[i],arm,True)[0]
            loss=loss+F.cross_entropy(pred,labels[q])+F.cross_entropy(lm.flatten(0,1),y[i].flatten())
        opt.zero_grad(set_to_none=True)
        loss.backward()
        opt.step()
        losses.append(loss.item())
    return losses

@torch.no_grad()
def evaluate(board,seed,model,x,y,tests):
    results={}
    model.eval()
    for arm in ARMS:
        logits=torch.cat([model(z,arm,True)[0] for z in x.split(32)])
        ce=F.cross_entropy(logits.flatten(0,1),y.flatten(),reduction='none').reshape_as(y)
        results[arm]=dict(wiki_nll=ce[:256].mean().item(),python_nll=ce[256:].mean().item(),
                          text_sha256=digest(logits.argmax(-1).tolist()),text_wall_s=[])
        if arm=='Neural':
            ref=logits
        elif arm!='BagPool':
            need(torch.equal(ref,logits),'changed text logits')
        if arm=='BagPool':
            need(bool(torch.isfinite(logits).all()),'bag text')
        for _ in range(8):
            model(x[:32],arm,True)
    # Paired rotations, include device header inspection in the actual layer.
    for rep in range(4):
        for j in range(4):
            arm=ARMS[(j+rep)%4]
            def passthrough():
                for i in range(160):
                    start=(i%10)*32
                    model(x[start:start+32],arm,True)
            _,m=board.measure(f'{seed}/{arm}/text{rep}',160*32*64,passthrough)
            results[arm]['text_wall_s'].append(m['wall_s'])
    for arm in ARMS:
        def structured():
            records=[]
            for meta,ids in tests:
                logits,routed=model(ids,arm)
                pred=logits.argmax(-1).tolist()
                status=[False]*len(pred) if routed is None else routed.tolist()
                ok=[a==b for a,b in zip(pred,meta['gold'])]
                records.append(dict(**meta,pred=pred,verified=status,tokens=ids.numel(),accuracy=sum(ok)/32,
                                    contrast=sum(a and b for a,b in zip(ok[::2],ok[1::2]))/16))
            return records
        records,_=board.measure(f'{seed}/{arm}/graph',sum(ids.numel() for _,ids in tests),structured)
        results[arm]['graph']=records
    return results

def study(board,pre):
    windows=read('windows.json')
    output=[]
    for seed in pre['seeds']:
        torch.manual_seed(seed)
        x,y,xt,yt,batches,tests=setup(seed,windows)
        model=Hybrid().cuda()
        losses=train(model,x,y,batches)
        out=evaluate(board,seed,model,xt,yt,tests)
        print(seed,{k:sum(v['text_wall_s']) for k,v in out.items()},flush=True)
        output.append(dict(seed=seed,losses=losses,arms=out))
        del model,x,y,xt,yt,batches,tests
        cleanup()
    return output
if __name__=='__main__':
    run('E2',study)
