"""Causal sequence classifiers with optional online width growth and graph execution."""
import math
import torch
from torch import nn
import torch.nn.functional as F
from tasks import ACTIONS

C=256
DEPTH=12
GROW=('Age','Global','Freeze')
ARMS=('Dense','Loxo','Meridian',*GROW)

class Map(nn.Module):
    def __init__(self,i,o,last=False):
        super().__init__()
        self.old=nn.Parameter(torch.randn(o,i)/math.sqrt(i))
        self.last=last
    def expand(self,active):
        o,i=self.old.shape
        self.outgoing=nn.Parameter(torch.zeros_like(self.old))
        if not self.last:
            self.incoming=nn.Parameter(torch.randn(o,2*i,device=self.old.device)*(float(active)/math.sqrt(i)))
    def forward(self,x):
        if not hasattr(self,'outgoing'):
            return F.linear(x,self.old)
        # Preserve the original GEMM reduction shape, including BF16 rounding.
        left,right=x.chunk(2,-1)
        y=F.linear(left.contiguous(),self.old)+F.linear(right.contiguous(),self.outgoing)
        if self.last:
            return y
        return torch.cat((y,F.linear(x,self.incoming)),-1)

def norm(x):
    # Separate 128-channel RMS statistics preserve the original stream at birth.
    return torch.cat([F.rms_norm(y.contiguous(),(128,),eps=1e-5) for y in x.split(128,-1)],-1)

def rotate(x,c,s):
    a,b=x.float().unflatten(-1,(-1,2)).unbind(-1)
    return torch.stack((a*c-b*s,a*s+b*c),-1).flatten(-2)

class Block(nn.Module):
    def __init__(self,d,stage,dense):
        super().__init__()
        self.dense=dense
        self.stride=4**stage
        self.a,self.b,self.v,self.o=[Map(d,d) for _ in range(4)]
        self.up,self.gate,self.down=Map(d,2*d),Map(d,2*d),Map(2*d,d)
        with torch.no_grad():
            self.o.old.div_(math.sqrt(12))
            self.down.old.div_(math.sqrt(12))
        if dense:
            t=torch.arange(4097)[:,None]*10000.**(-torch.arange(32)/32.)
            self.register_buffer('cos',t.cos())
            self.register_buffer('sin',t.sin())
        else:
            self.beta=nn.Parameter(torch.arange(d//2)/(2.*d))
            self.omega=nn.Parameter(torch.logspace(math.log10(.25),math.log10(12.),d//2))
            self.register_buffer('lags',torch.arange(4)*self.stride)
    def forward(self,x,past,cache):
        h=norm(x)
        a,b,v=self.a(h),self.b(h),self.v(h)
        if self.dense:
            start=0 if past is None else past[0].size(2)
            def heads(z):
                return z.unflatten(-1,(-1,64)).transpose(1,2)
            def rope(z):
                return rotate(heads(z),self.cos[start:start+x.size(1)],self.sin[start:start+x.size(1)]).to(v.dtype)
            q,k,v=rope(a),rope(b),heads(v)
            if past is not None:
                k,v=torch.cat((past[0],k),2),torch.cat((past[1],v),2)
            if cache is not None:
                cache.append((k,v))
            z=F.scaled_dot_product_attention(q,k,v,is_causal=past is None).transpose(1,2).flatten(-2)
        else:
            if past is not None:
                v=torch.cat((past,v),1)
            if cache is not None:
                cache.append(v)
            idx=torch.arange(v.size(1)-x.size(1),v.size(1),device=x.device)[:,None]-self.lags
            u=v[:,idx.clamp_min(0)]
            beta,omega=self.beta,self.omega
            if hasattr(self,'beta2'):
                beta=torch.cat((beta,self.beta2))
                omega=torch.cat((omega,self.omega2))
            t=self.lags[:,None]/64
            decay=(-t*beta.square()).exp()
            phase=t*omega
            y=rotate(u,phase.cos()*decay,phase.sin()*decay)
            y=(y*(idx>=0)[...,None]).mean(2)
            z=torch.lerp(b.float(),y,torch.sigmoid(a.float()))
        x=x+self.o(z)
        h=norm(x)
        return x+self.down(F.silu(self.gate(h))*self.up(h))

def refine(z,v):
    for _ in range(DEPTH):
        z=z+v
        v=.5*torch.roll(v,1,-1)
    return z

def stop(z,v):
    # Remove certified rows. Each decision row has 2 or 5 logits.
    ids=torch.arange(len(z),device=z.device)
    pred=torch.empty_like(ids)
    used=torch.empty_like(ids)
    for i in range(1,DEPTH+1):
        z=z+v
        v=.5*torch.roll(v,1,-1)
        top=z.topk(2).values
        eps=1e-5*(1+z.abs().amax(1)+v.abs().amax(1))
        done=(top[:,0]-top[:,1]>4*v.abs().amax(1)+eps) | (i==DEPTH)
        pred[ids[done]]=z[done].argmax(1)
        used[ids[done]]=i
        ids,z,v=ids[~done],z[~done],v[~done]
        if not ids.numel():
            break
    return pred,used

class Model(nn.Module):
    def __init__(self,arm):
        super().__init__()
        self.arm=arm
        self.loop=arm in GROW or arm=='Meridian'
        d=C//2 if arm in GROW else C
        self.emb=nn.Embedding(24,d)
        self.blocks=nn.ModuleList(Block(d,i,arm=='Dense') for i in range(6))
        self.head=Map(d,27*(7 if self.loop else 1),True)
        if arm=='Meridian':
            self.router=nn.Parameter(torch.randn(24,24)*.03)
            self.register_buffer('actions',torch.tensor(ACTIONS))
            self.register_buffer('mask',(torch.arange(24)<6)[:,None]!=(torch.arange(24)<6)[None,:])
            self.gate=nn.Linear(d,1)

    def expand(self,active):
        self.newemb=nn.Parameter(torch.randn_like(self.emb.weight)*float(active))
        for layer in self.blocks:
            layer.beta2=nn.Parameter(layer.beta.detach().clone())
            layer.omega2=nn.Parameter(layer.omega.detach().clone())
        for layer in list(self.modules()):
            if isinstance(layer,Map):
                layer.expand(active)

    def trunk(self,tokens,past=None,cache=None):
        x=self.emb(tokens)
        if hasattr(self,'newemb'):
            x=torch.cat((x,F.embedding(tokens,self.newemb)),-1)
        for i,layer in enumerate(self.blocks):
            x=layer(x,None if past is None else past[i],cache)
        return norm(x[:,-1])

    def route(self,tokens,hard=False,past=None):
        with torch.autocast('cuda',enabled=False):
            scores=self.router.masked_fill(self.mask,-1e9)
            ops=self.actions[scores.argmax(1)] if hard else (scores.softmax(-1)@self.actions.flatten(1)).view(-1,5,5)
            states=ops[tokens]
            while states.size(1)>1:
                states=states[:,::2]@states[:,1::2]
            t=states[:,0]
            return t if past is None else past@t

    def logits(self,h,bridge=None):
        raw=self.head(h).float()
        z=raw[:,:27]
        if bridge is not None:
            p=bridge[:,0,0]*2
            probs=torch.cat((bridge.flatten(1),torch.stack((1-p,p),1)),1)
            z=z+torch.sigmoid(self.gate(h).float())*probs.clamp(1e-6,1).log()
        if not self.loop:
            return z,None,z.new_zeros(())
        u,w=raw[:,27:].view(-1,27,2,3).unbind(2)
        s=F.normalize(u,dim=-1,eps=1e-5)
        torque=torch.linalg.cross(s,w)
        return z,torque[...,0],torque.square().sum(-1).mean()

def split(z):
    n=len(z)//2
    return z[:n,:25].reshape(-1,5),z[n:,25:]

def outputs(z,v):
    return [refine(y,u) for y,u in zip(split(z),split(v))] if v is not None else split(z)
