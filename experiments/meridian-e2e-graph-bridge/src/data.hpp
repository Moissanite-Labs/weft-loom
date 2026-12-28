#pragma once
#include "machine.hpp"

namespace meridian {
// Only the teacher has the private substitution. Targets are computed
// independently of the student's transition tables.
struct Corpus {
    int t,v;
    Word symbol,truth;
    std::mt19937 gen;
    Words xs,ys;
    int draw(int n) { return int(gen()%n); }
    Corpus(const Machine& m, int seed): t(m.t),v(m.v),symbol(v),truth(v),gen(15011+seed*37+t) {
        std::iota(symbol.begin(),symbol.end(),0);
        std::shuffle(symbol.begin(),symbol.end(),gen);
        for(int u=0;u<v;++u) {
            int i=symbol[u];
            if (t==Decimal) truth[u]=i<100 ? 1+i/10+i%10 : 0;
            else truth[u]=i<m.k-1 ? i+1 : 0;
        }
        for (int j=0;j<200;++j) {
            int size=t==Decimal ? 4+draw(13) : j<140 ? 2+draw(2) : 4+draw(13);
            Word x=random(size);
            if (t==Decimal && j<v) x.back()=j;
            xs.push_back(x);
            ys.push_back(answer(x));
        }
    }
    Word random(int len) {
        Word x(len);
        for(int& u:x) u=draw(v);
        return x;
    }
    Word answer(const Word& x) const {
        if(t==Decimal) {
            Word y;
            int carry=0;
            for(int u:x) {
                int i=symbol[u];
                if(i>=100) continue;
                int total=i/10+i%10+carry;
                y.push_back(total%10);
                carry=total/10;
            }
            y.push_back(carry);
            return y;
        }
        Word y(t==Symmetric?5:4,0);
        if(t!=Boundary) std::iota(y.begin(),y.end(),0);
        static constexpr int pairs[][2]={{0,1},{0,2},{0,3},{0,4},{1,2},{1,3},{1,4},{2,3},{2,4},{3,4}};
        static constexpr int links[][2]={{0,1},{0,2},{0,3},{1,2},{1,3},{2,3}};
        for (int u:x) {
            int i=symbol[u];
            if (t==Pointer && i<12) {
                int a=i/3,b=i%3;
                for(int& p:y) if(p==a) p=b+(b>=a);
            } else if(t==Symmetric && i<11) {
                for (int& p:y) {
                    if(i==10) p=(p+1)%5;
                    else if(p==pairs[i][0]) p=pairs[i][1];
                    else if(p==pairs[i][1]) p=pairs[i][0];
                }
            } else if(t==Boundary && i<6) {
                y[links[i][0]]^=1;
                y[links[i][1]]^=1;
            }
        }
        return y;
    }
};
} // namespace meridian
