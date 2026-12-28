"""Two paired sequence tasks. Labels use permutation indexing and boolean reachability."""
import numpy as np

GROUP=np.array([[1,0,2,3,4],[0,2,1,3,4],[0,1,3,2,4],[0,1,2,4,3],
                [1,2,3,4,0],[0,1,2,3,4]])
PART=np.array([[0,0,1,1],[0,1,0,1],[0,1,1,0]])
EDGES=np.array([(p[:,None]^swap)==q[None,:] for p in PART for q in PART for swap in range(2)])
ACTIONS=np.zeros((24,5,5),dtype='f')
ACTIONS[:6]=np.eye(5)[GROUP]
ACTIONS[6:,:4,:4]=EDGES*.5
ACTIONS[6:,4,4]=1

def packet(seed,split,index,n,L):
    rng=np.random.default_rng([742,seed,split,index,n,L])
    g=rng.integers(6,size=(n,L))
    partitions=rng.integers(3,size=(n,L+1))
    switches=rng.integers(2,size=(n,L))
    r=6*partitions[:,:-1]+2*partitions[:,1:]+switches
    # All five images, in input order. Compose adjacent functions in parallel.
    a=GROUP[g]
    while a.shape[1]>1:
        a=np.take_along_axis(a[:,1::2],a[:,::2],axis=2)
    # Boolean adjacency products use existence of a path, irrespective of path count.
    b=EDGES[r]
    while b.shape[1]>1:
        b=b[:,::2]@b[:,1::2]
    y=b[:,0,0,0].astype(np.int64)
    if not np.array_equal(y,1-switches.sum(1)%2):
        raise ArithmeticError('graph parity check')
    return np.concatenate([g,r+6]),a[:,0],y
