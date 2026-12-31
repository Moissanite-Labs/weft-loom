"""Ordered perfect matchings. Each parameter row is shared across examples."""
from math import gcd
import torch
import triton
import triton.language as tl


def schedule(d, shifts, device="cuda"):
    """Pack even cycles in traversal order, one plane per column of each pass."""
    indices = []
    for s in shifts:
        g = gcd(d, s)
        m = d//g
        if m % 2 or m < 2:
            raise ValueError("fast path requires even cycles")
        for c in range(1 if m == 2 else 2):
            indices.append([[(r+(i+c+j)*s)%d for r in range(g)
                             for i in range(0,m,2)] for j in (0,1)])
    return torch.tensor(indices, device=device, dtype=torch.int32)


@triton.jit
def _pairs(X, A, IDX, Y, G, DX, DA, N, D: tl.constexpr, B: tl.constexpr,
           W: tl.constexpr, BACK: tl.constexpr, DOUBLE: tl.constexpr):
    row = tl.program_id(0)*B + tl.arange(0,B)
    col = tl.program_id(1)*W + tl.arange(0,W)
    valid = col < D//2
    mask = (row[:,None] < N) & valid[None,:]
    i = tl.load(IDX+col, valid, 0)
    j = tl.load(IDX+D//2+col, valid, 0)
    u = row[:,None]*D+i[None,:]
    v = row[:,None]*D+j[None,:]
    dtype: tl.constexpr = tl.float64 if DOUBLE else tl.float32
    a = tl.load(A+col, valid, 0.).to(dtype)
    h = 2.0/(1.0+a*a)
    k = (a*h)[None,:]
    p = tl.load(X+u, mask, 0.).to(dtype)
    q = tl.load(X+v, mask, 0.).to(dtype)
    if BACK:
        r = tl.load(G+u, mask, 0.).to(dtype)
        s = tl.load(G+v, mask, 0.).to(dtype)
        tl.store(DA+tl.program_id(0)*(D//2)+col, h*tl.sum(s*p-r*q,0), valid)
        tl.store(DX+u, r+k*(s-a[None,:]*r), mask)
        tl.store(DX+v, s-k*(r+a[None,:]*s), mask)
        k = -k
        a = -a
    tl.store(Y+u, p-k*(q+a[None,:]*p), mask)
    tl.store(Y+v, q+k*(p-a[None,:]*q), mask)


def _run(x, a, idx, grad=None):
    d = x.shape[-1]
    n = x.numel()//d
    w = min(triton.next_power_of_2(d//2), 64)
    b = 1024//w
    grid = (triton.cdiv(n,b), triton.cdiv(d//2,w))
    back = grad is not None
    x = x.contiguous()
    buf = [torch.empty_like(x) for _ in range(2)]
    if back:
        grad = grad.contiguous()
        dbuf = [torch.empty_like(grad) for _ in range(2)]
        parts = a.new_empty((len(a),grid[0],d//2))
    for step in range(len(a)):
        k = len(a)-1-step if back else step
        y = buf[step%2]
        dx = dbuf[step%2] if back else None
        _pairs[grid](x, a[k], idx[k], y, grad, dx, parts[k] if back else None,
                     n,d,b,w,back,x.dtype == torch.float64)
        x,grad = y,dx
    return (grad,parts.sum(1),None) if back else x


def validate_schedule(idx, d):
    """Each pass must visit every channel exactly once across both endpoints."""
    if (d < 2 or d%2 or idx.ndim != 3 or not len(idx) or
            idx.shape[1:] != (2,d//2) or not idx.is_contiguous() or
            idx.dtype not in (torch.int32,torch.int64)):
        raise ValueError("invalid packed schedule")
    # Avoid a host synchronization on every reuse of a static device buffer.
    # In-place edits bump the tensor version. Inference tensors lack a counter.
    cacheable = idx.is_cuda and not idx.is_inference()
    if cacheable:
        key = (idx.data_ptr(),idx._version,d)
        if getattr(idx,"_matching_checked",None)==key:
            return
    vertices = idx.flatten(1).sort(dim=1).values
    expected = torch.arange(d,device=idx.device,dtype=idx.dtype)
    if not torch.equal(vertices,expected.expand_as(vertices)):
        raise ValueError("each pass must be a perfect matching")
    if cacheable:
        idx._matching_checked = key


class Matching(torch.autograd.Function):
    @staticmethod
    def forward(ctx, x, a, idx):
        d = x.shape[-1]
        validate_schedule(idx,d)
        if (not a.is_contiguous() or a.shape != (len(idx),d//2) or
                idx.device != x.device or a.device != x.device):
            raise ValueError("invalid packed schedule")
        z = _run(x,a,idx)
        ctx.save_for_backward(z,a,idx)
        return z

    @staticmethod
    def backward(ctx, g):
        return _run(*ctx.saved_tensors,grad=g)


matching = Matching.apply


def eager(x,a,idx):
    for t, pair in zip(a,idx):
        u,v = pair.unbind()
        p,q = x[...,u],x[...,v]
        c,s = (1-t*t)/(1+t*t),2*t/(1+t*t)
        y = torch.empty_like(x)
        y[...,u],y[...,v] = c*p-s*q,s*p+c*q
        x = y
    return x
