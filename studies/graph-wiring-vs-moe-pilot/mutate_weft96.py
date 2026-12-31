"""In-memory source and fixture faults. No output files, compiler, or child processes."""
import argparse
import json
import os
from pathlib import Path
from fractions import Fraction as Q

os.environ.update(CUDA_VISIBLE_DEVICES='', PYTHONDONTWRITEBYTECODE='1')
ROOT=Path(__file__).resolve().parent


def ensure(ok,label):
    if not ok:
        raise ValueError(label)


def load(name,old=None,new=None):
    source=(ROOT/name).read_text()
    if old is not None:
        ensure(source.count(old)==1,'ambiguous edit '+old)
        source=source.replace(old,new)
    ns={'__name__':'mutant','__file__':str(ROOT/name)}
    exec(compile(source,name,'exec'),ns)
    return ns


def run():
    killed={}
    survivors=[]
    wrong={}
    def trial(tag,exception,reason,probe):
        ensure(tag not in killed and tag not in wrong and tag not in survivors,'duplicate')
        try:
            probe()
        except Exception as e:
            if type(e) is exception and str(e)==reason:
                killed[tag]=reason
            else:
                wrong[tag]=[type(e).__name__,str(e)]
        else:
            survivors.append(tag)

    theory='verify_weft96_theory.py'
    pilot='run_weft96_pilot.py'
    clean=load(theory)
    ensure(len(clean['verify']())==3,'clean theory')
    edits=[
        ('diamond edge','(0, 2), (1, 3)','(0, 1), (1, 3)','diamond geometry'),
        ('omit orders','for order in permutations(w)','for order in [w]','term coverage'),
        ('law flip',"'first', 1, 0, True, False","'first', 1, 0, True, True",'law audit'),
        ('omit schedule','sorted(set(permutations(word)))','sorted(set(permutations(word)))[1:]','schedule coverage'),
        ('fold domain','d = ((0, 1), (2, 3))','d = fold(w)','diamond separation'),
        ('nonassoc tie',"'reducible', 2, 4","'reducible', 2, 1",'diamond separation'),
        ('duplicate wire','(x-y) % 5','(x+y) % 5','shared subtraction'),
        ('comb order','3, (0,(1,2))','3, ((0,1),2)','right comb'),
        ('lost port','op(1,0),0','0,0','rational split'),
        ('zero L',"'L': ((1,0,0)","'L': ((0,0,0)",'full rank optimum'),
        ('decoy rank','and j == 0','and j <= 1','strict optimum'),
        ('edge score','energy = {p:sum','energy = {p:0*sum','unique greedy trap'),
        ('bad synergy','gap = Q(ranks[good]','gap = Q(1+ranks[good]','synergy'),
        ('missing enable','(3,5),(4,5)','(3,5),(3,5)','typed join ports'),
        ('triple leak','for n in range(3)\n                   for s','for n in range(4)\n                   for s','indistinguishable triples'),
        ('closure depth','range(len(edges))','range(1)','closure collision'),
        ('no revocation',"r=='revokes'","r=='retracted'",'closure collision'),
        ('threshold order','Q(1,4), Q(1,2)','Q(2,3), Q(1,2)','threshold obstruction'),
        ('one gate','if separate and len(eligible)==1','if False','revoked singleton'),
        ('drop count','i < 52','i < 51','singleton separation'),
        ('ledger omission',"'T3': theorem3()","'missing': theorem3()",'complete ledger')]
    for tag,old,new,reason in edits:
        m=load(theory,old,new)
        trial('theory '+tag,m['Rejected'],reason,m['verify'])

    p=load(pilot)
    p['prereg']()
    err=p['Invalid']
    train,test,_,coeff,cues=p['generate'](101,2)
    case=test[0]
    p['inspect'](case,2,coeff,cues,True)
    def inspect(row):
        p['inspect'](row,2,coeff,cues,True)
    def replace(seq,i,v):
        return seq[:i]+(v,)+seq[i+1:]
    for tag,row,reason in [
        ('padded layout',case._replace(raw=case.raw[:-1]),'layout'),
        ('duplicate key',case._replace(raw=replace(case.raw,5,case.raw[6])),'foreign keys'),
        ('revoked labels',case._replace(raw=case.raw[:35]+(0,)*10+case.raw[45:]),'closure'),
        ('wrong route',case._replace(label=replace(case.label,5,case.label[5]^1)),'cue'),
        ('gold tamper',case._replace(label=replace(case.label,47,99)),'trace labels'),
        ('support in test',train[0],'operator split')]:
        trial('fixture '+tag,err,reason,lambda:inspect(row))
    for key in ['A_raw','A_order','B_raw','B_program','B_depth','B_pairs','B_semantic_pairs']:
        p['disjoint']({key:[{1},{2}]},{})
        trial('overlap '+key,err,'overlap '+key,
              lambda:p['disjoint']({key:[{1,2},{2,3}]},{}))

    for phase,rows,fit in [('fit',train,True),('eval',test,False)]:
        goal=p['expected_cost'](rows,fit,adapt=True)
        p['check_cost'](goal.copy(),goal)
        for key,value in goal.items():
            if value:
                trial('budget '+phase+' '+key,err,'budget',
                      lambda:p['check_cost']({**goal,key:value+1},goal))
    layout=[224,13024,13928,112]
    p['memory_check'](*layout)
    for i,key in enumerate(('weights','model','arena','meter')):
        drift=layout.copy()
        drift[i]+=4
        trial('memory '+key,err,'memory layout',lambda:p['memory_check'](*drift))
    trial('batch flip',err,'batch drift',lambda:p['check_batch'](b'12',b'13'))
    trial('adapt mask',err,'trained state',lambda:p['check_state'](train,2,1,[0]*56))
    trial('score truncation',err,'score length',lambda:p['score']('111',test,[]))
    trial('empty tie',err,'negative control',
          lambda:p['gates']({'111':{'correct':511}}, {}, {}))
    trial('bad ceiling',err,'oracle ceiling',lambda:p['gates'](
        {k:{'correct':512} for k in ['111','fixed','retrieval']},
        {'oracle':{'correct':511},'111':{'correct':512}},{}))
    def scoring(ns):
        # One hit and one miss at each possible first fault, evaluated on both lanes.
        right=case.label[:10]+(0,)*12+case.label[-2:]+(0,)
        wrong_ans=replace(right,23,99)
        outs=[right,wrong_ans,replace(wrong_ans,0,right[0]^1),replace(wrong_ans,5,right[5]^1)]
        c=ns['score']('111',[case]*4,outs)
        ensure(c['correct']==1,'exact pair')
        ensure([c[b] for b in p['BUCKETS']]==[0,1,1,1],'error priority')
        ensure(ns['score']('retrieval',[case],outs[-1:])['nearest_answer']==1,'retrieval first')
        ensure(ns['sign']([0]*8)==1 and ns['sign']([1]*8)==Q(1,128),'exact sign')
        v=ns['compare']({'a':[1]*8,'b':[0]*8})
        ensure(v['a']['holm']=='1/64' and not v['b']['win'],'Holm')
        ensure(ns['verdict'](4,5)=='PARTIAL','promotion')
        one={a:{'correct':int(a=='111')*512} for a in p['ARMS'][:8]}
        ensure(ns['effects'](one)==dict(T='1/4',H='1/4',W='1/4',TH='1/2',
                                      TW='1/2',HW='1/2',THW='1'),'contrasts')
    scoring(p)
    for tag,old,new,reason in [
        ('score lane','hit=out[22:24]==label[-2:]','hit=out[22]==label[-2]','exact pair'),
        ('score polarity','hit=out[22:24]==label','hit=out[22:24]!=label','exact pair'),
        ('wrong choice bucket','if bad_pick:', 'if False:', 'error priority'),
        ('wrong route bucket','if bad_route:', 'if False:', 'error priority'),
        ('answer precedence',"if arm=='retrieval':","if arm=='none':",'retrieval first'),
        ('one sided','Q(2*sum(math.comb','Q(1*sum(math.comb','exact sign'),
        ('no adjustment','raw[k]*(len(raw)-i)','raw[k]','Holm'),
        ('promote tie',"if n==total else","if n>=total-1 else",'promotion'),
        ('contrast denominator','512*(2**(3-size))','512*(2**(4-size))','contrasts')]:
        m=load(pilot,old,new)
        trial(tag,ValueError,reason,lambda:scoring(m))
    m=load(pilot,"SEAL = '","SEAL = '0")
    trial('changed seal',m['Invalid'],'seal',m['prereg'])
    if survivors or wrong:
        raise RuntimeError((survivors,wrong))
    return dict(killed=len(killed),survivors=len(survivors),misattributed=len(wrong),
                assignments=killed)


if __name__=='__main__':
    argparse.ArgumentParser(allow_abbrev=False).parse_args()
    print(json.dumps(run(),sort_keys=True,indent=2))
