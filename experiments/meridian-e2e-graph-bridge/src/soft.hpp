#pragma once
#include "learn.hpp"
namespace meridian {
// Expected transitions. Addition predicts each emission from the carried
// distribution. There is no internal rounding of the recurrent state.
struct Soft {
    const Machine& m;
    Real p,trans;
    Soft(const Machine& model,const Weights& w):m(model),p(softmax(m,scores(m,w),1.)),
                                               trans(static_cast<std::size_t>(m.v)*m.n*m.n) {
        for(int u=0;u<m.v;++u) for(int s=0;s<m.n;++s)
            for(int a=0;a<m.k;++a)
                trans[(u*m.n+s)*m.n+m.to[a][s]]+=p[u*m.k+a];
    }
    Word predict(const Word& x) const {
        const int n=m.n;
        Word y;
        Real a(n),b(n);
        for(int r=0;r<m.rows;++r) {
            std::fill(a.begin(),a.end(),0.);
            a[r]=1;
            for(int u:x) {
                if(m.t==Decimal) {
                    double digit[11]={};
                    digit[10]=p[20*u];
                    for(int c=0;c<2;++c) for(int i=0;i<19;++i)
                        digit[(i+c)%10]+=a[c]*p[20*u+i+1];
                    int h=int(std::max_element(digit,digit+11)-digit);
                    if(h<10) y.push_back(h);
                }
                std::fill(b.begin(),b.end(),0.);
                for(int i=0;i<n;++i) if(a[i]!=0) {
                    const double* q=&trans[static_cast<std::size_t>(u*n+i)*n];
                    for(int j=0;j<n;++j) b[j]+=a[i]*q[j];
                }
                a.swap(b);
            }
            int h=int(std::max_element(a.begin(),a.end())-a.begin());
            if(m.t==Boundary) for(int j=0;j<4;++j) y.push_back((h>>j)&1);
            else y.push_back(h);
        }
        return y;
    }
};
} // namespace meridian
