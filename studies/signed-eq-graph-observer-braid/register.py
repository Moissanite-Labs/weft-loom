"""One-shot offline preregistration. Never replace a seal."""
import sys,time,json,datetime
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from inputs import ROOT,need,inputs,filehash,digest,read,lineage
from graph_fixture import DEPTHS,TASKS,corpus
def register():
    dest=ROOT/'PREREGISTRATION.json'
    checksum=ROOT/'PREREGISTRATION.sha256'
    need(not dest.exists() and not checksum.exists() and not (ROOT/'STAGE1_VERDICT.json').exists(),'already registered')
    sources=inputs()
    seeds=[14011,14029,14057]
    windows=read(ROOT/'windows.json')
    text=[list(bytes.fromhex(x)) for tag in ('wiki','python') for _,_,x in windows[tag+'_test']]
    graphs={f'{s}/{h}/{t}':corpus(s,h,t,text)[3] for s in seeds for h in DEPTHS for t in TASKS}
    files=['register.py','inputs.py','graph_fixture.py','windows.json','guard.sh','runtime.py',
           'nvml_meter.py','exp1_signed_eq.py','exp2_invariant_graph.py','exp3_lfm3_deconv.py',
           'law4.py','finalize.py','run_r4.py','verify_standalone.py','verify_original_audit.py']
    pre=dict(study='signed-eq-graph-observer-braid',gpu='RTX 3080 Laptop GPU',seeds=seeds,inputs=sources,
      files={k:filehash(ROOT/k) for k in files},
      protocol='Local offline only, no Lean, no publication or saved weights. Exact source pins specify all defaults. Disjoint official byte windows from windows.json. No test selection, no arm tuning. Three held-out seeds, rotate E1 arms. One complete attempt per experiment. Only infrastructure failure permits a logged identical-design retry. Any missing receipt, failed check, or nonfinite metric blocks promotion.',
      host=dict(guard='resource-guard --exec --min-mem-gib 10 --require-gpu-idle --timeout-seconds 900',
       torch='2.15.0+cu132',cuda='13.2',triton='3.9.0',device=0,allocator_fraction=.74,peak_exclusive_gib=6.8,
       cleanup_bytes=0,post_exclusive_mib=50,weights=0),
      power='libnvidia-ml 10 ms background polling during run, >=10 Hz per window, bracket synchronized work with point samples, trapezoids. J/token and reciprocal, W and Wh per interval, gross GPU board draw including idle, no baseline subtraction. Polls may lag or repeat. No CPU, RAM, mains or facility energy.',
      E1=dict(arms={'Base':0,'Signed':-2,'WrongSign':2,'InertialWave':None},lengths=[64,128,256],
        architecture='4 FP32 residual blocks D128, 4x32 causal self-attention, learned drive, 64 complex pairs, SiLU. a=1+.05 tanh from first token, b=.19+.07 tanh from current. K=aI+bJ. J(x,y)=(-y,x). Implicit VJP. Wave K=aI-b S_d, d=1,2,4,8 causal grounded Laplacian, chi=Jwave=1, drag 2 sqrt(a) per lane, BAOAB zero noise.',
        solver='Zero initial, midpoint dt=.65 B=I+gamma J, B transpose on adjoint. Wave step .65. Joint Frobenius residual / max(rhs norm,1e-30) <1e-4 on each solve, cap64. Require every tick finite and norm/rhs <4, no cap misses, FP64 VJP relative errors <.001 vs direct, no unroll.',
        train='128 updates, each 16 real 64-byte next-token sequences and 16 phase sequences, sum of mean CEs. IID binary distractors, marked start and query bits, final XOR. Paired torch RNG seed+10000. AdamW fused .002 wd .01, grad clip1, no dropout. Two discarded warmup steps then reset. Time complete train including solves, affine setup, monitoring, optimizer, exclude construction, warmup and resident fixture. Tokens count all 262144 input positions.',
        evaluation='Validation 128 and test 256 sequences at 64. Extra 64 sequences per longer T. 512 phase trials per T. Decode one test byte prefix greedy full-prefix recomputation 64 new tokens including head, all four solves and setup. No KV cache. NLL in nats per byte.',
        gate='PASS iff each seed train and decode ms ratios <=.85 and corresponding tok/J ratios >=1.15 versus Base, Wiki test T64 NLL delta <=.01, strictly lower training total ticks and train and decode wall vs WrongSign. PARTIAL if quality and sign criteria all hold and at least one of the four efficiency thresholds holds on all seeds. Else FALSIFIED. Report individual guards and stress accuracy.'),
      E2=dict(graph_plans=graphs,depths=list(DEPTHS),tasks=list(TASKS),arms=['Neural','SurfaceRouter','InvariantGraphLayer','BagPool'],
        design='32 canonical train pairs, 16 unseen test pairs per seed, task and depth. Two lanes and one interior 2-switch. Weighted alternative direct 255, exact distance prediction, parity must flip. S4 swap neighboring noncommuting labels. Reuse pairs canonical and unseen shuffled, root-moving relabel and interleaved genuine held-out Wiki/MBPP bytes. Exact histogram and degree checks. CPU Dijkstra or permutation reference.',
        model='2 causal 4x16 attention blocks FF128 learned positions. Shared learned sequence backbone for Neural and routed arms. Surface requires sorted edge triples, canonical root 0. Exact mean histogram head for BagPool. 144 steps with 16 text and 16 canonical graph records, full CE for Neural and BagPool on both, AdamW fused .002 wd .01. Use type-homogeneous batches. Reserved 256 answer slots in residual. GPU sparse min-plus with tight-edge witness or word-path and inverse check.',
        text='256 Wiki and 64 Python held-out 64-byte continuations. Timed 4 cyclic rotations of 160 x B32 with 8 warm-ups. Compare sums of synchronized windows per seed, including device cue inspection. Graph energy denominator serialized input tokens including cue, query, noise and end.',
        gate='Every seed, depth, task and unseen serialization accuracy >=.98, path-pair both-correct >=.98 for reach and full distance in every such cell, BagPool accuracy <=.55 per cell. SurfaceRouter pooled canonical minus perm >=.30 per seed. Identical routed and Neural text logits, overhead <.15 per seed. PASS all. PARTIAL if invariant accuracy and pair gates pass but other checks miss. Else FALSIFIED.'),
      E3=dict(seeds={k:lineage(k)['seed'] for k in ('wiki','python','arabic')},arms=['Teacher','Raw','M2','SpecDeconv','Permuted'],
        protocol='Pinned base BF16 teacher, raw A, scale-only M2 and runtime, swap LUT labels 2 and 13. Require 153 changed scales only and exact 9 prior BF16 test logit hashes. BOS 124894. Per lineage prefill train 48x64 batch4 only, skip validation, cold reload each arm and reset caches. Token-by-token B4 test 8x64. Score in 64-row full-vocabulary chunks. Time forward including cached body, receiver and chunked head, exclude load, training and scoring.',
        estimator='Per 32-channel group stack final M2 z and layer -4 w1 inputs. Uncentered FP64 X second moment, rank16 principal regression to E=z-teacher, ridge .01 mean eigenvalue, D=XB, P=D.T D/n, R=(E-D).T(E-D)/n. W=B(P+R+1e-5 mean_diag(P+R) I)^(-1)P. Apply z-XW FP32 then BF16. Null permutes all 2048 channels identically at both taps and undoes output permutation with plan seed, preserving operator spectrum. No other denoiser or tuning.',
        gate='Joint strict reductions of mean teacher forward KL and target NLL vs M2 in >=2/3 sources AND both metrics jointly lower on >=18/24 windows. Same two thresholds vs Permuted and no pooled joint gain of Permuted over M2. PASS if all. PARTIAL if joint source threshold vs M2 holds or both pooled metrics improve vs M2, without full PASS. Otherwise FALSIFIED.'),
      verification='No bare Python asserts. Verifier byte-identical stdout across -I -B, -I -O -B, -I -B -W error. Require >=30 semantic and source mutation rejections at 100 percent.')
    pre['sealed_ns']=time.time_ns()
    pre['utc']=datetime.datetime.now(datetime.timezone.utc).isoformat()
    with dest.open('x') as fp:
        fp.write(json.dumps(pre,indent=2,sort_keys=True)+'\n')
    with checksum.open('x') as fp:
        fp.write(filehash(dest)+'  PREREGISTRATION.json\n')
    dest.chmod(0o444)
    checksum.chmod(0o444)
    print(checksum.read_text())
if __name__=='__main__':
    register()
