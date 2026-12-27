#include "local.hpp"
#include <iostream>
#include <map>
#include <set>
#include <string>
#include <tuple>

using namespace lab;
namespace {
constexpr int R=2, NS=192, TS=96, GENERATIONS=10, CHILDREN=128;
using Key=std::array<int,4+2*L>;
using Cell=std::array<int,4>;
const double rates[]={1./128,1./32,1./8,1./2};
struct Individual {
    Program p;
    int rate=0,idx=0;
    // Denominators 2, 2, 3, 2 (tasks), each multiplied by R*TS.
    std::array<int,4> acc{};
    int merit() const {
        return 3*acc[0]+3*acc[1]+2*acc[2]+3*acc[3];
    }
    Cell cell() const {
        return {(acc[0]+acc[3])*16/(4*R*TS),acc[1]*16/(2*R*TS),
                acc[2]*16/(3*R*TS),p.len};
    }
    Key key() const {
        Key k{p.input,p.route,p.len,rate};
        for (int i=0;i<p.len;++i) {
            k[4+2*i]=p.tape[i].op;
            k[5+2*i]=p.tape[i].op<B?p.tape[i].port:0;
        }
        return k;
    }
};
struct Archive {
    std::map<Cell,Individual> cells;
    std::set<Key> seen;
    std::vector<Data> suite;
    Rng rng{710381};
    Archive() {
        for (int seed=101;seed<101+R;++seed) {
            suite.emplace_back(seed,1,0,false);
            suite.emplace_back(seed,2,0,false);
            for (int bits:{1,2,4}) suite.emplace_back(seed,3,bits,false);
            suite.emplace_back(seed,4,0,false);
        }
    }
    void trial(Individual ind) {
        if (!seen.insert(ind.key()).second) return;
        ind.idx=int(seen.size());
        ind.acc.fill(0);
        for (const auto &a:suite) {
            Network n(a);
            for (int i=0;i<NS;++i) {
                const auto &ex=a.train[i];
                n.forward(ex.x,a);
                Phase(ind.p,n,a,ex.target).propose(n,a,ex,ind.p);
                n.commit(a,rates[ind.rate]);
            }
            if (a.task==2) ind.acc[1]+=n.score(a,1,TS)+n.score(a,2,TS);
            else ind.acc[a.task-1]+=(a.task==3?1:2)*n.score(a,0,TS);
        }
        Cell c=ind.cell();
        auto it=cells.find(c);
        if (it==cells.end() || it->second.merit()<ind.merit()) cells[c]=ind;
    }
    Gate random_gate() { return {rng.pick(O),rng.pick(P)}; }
    Individual mutate(Individual ind) {
        Program &p=ind.p;
        for (int k=1+rng.pick(3);k>0;--k) {
            int i=rng.pick(p.len);
            switch(rng.pick(8)) {
                case 0: p.input=rng.pick(P); break;
                case 1: p.route=rng.pick(4); break;
                case 2: ind.rate=rng.pick(4); break;
                case 3: p.tape[i].port=rng.pick(P); break;
                case 4: p.tape[i].op=rng.pick(O); break;
                case 5: if (p.len<L) p.tape[p.len++]=random_gate(); break;
                case 6: if (p.len>1) --p.len; break;
                case 7: p.tape[i]=random_gate(); break;
            }
        }
        return ind;
    }
    void run() {
        // All unary and ordered binary depth-one expressions, no preferred pairs.
        for (int x=0;x<P;++x) for (int o=0;o<O;++o)
            for (int y=0;y<(o<B?P:1);++y) {
                Individual a;
                a.p.input=x;
                a.p.tape[0]={o,y};
                a.p.route=rng.pick(4);
                a.rate=rng.pick(4);
                trial(a);
            }
        for (int g=0;g<GENERATIONS;++g) {
            std::vector<Individual> parents;
            for (const auto &c:cells) parents.push_back(c.second);
            auto goal=seen.size()+CHILDREN;
            while (seen.size()<goal)
                trial(mutate(parents[rng.pick(int(parents.size()))]));
        }
        std::cout<<seen.size()<<' '<<cells.size()<<'\n';
        for (const auto &[c,a]:cells) {
            std::cout<<a.idx;
            for (int z:c) std::cout<<' '<<z;
            for (int z:a.acc) std::cout<<' '<<z;
            for (int z:a.key()) std::cout<<' '<<z;
            std::cout<<'\n';
        }
    }
};
}
int main() { Archive{}.run(); }
