#pragma once
#include "world.hpp"

namespace lab {
constexpr int P=12, B=5, O=12, L=4;
struct Gate {
    int op=0,port=0;
    double apply(double a,double b) const {
        double z=0;
        switch(op) {
            case 0: z=a+b; break;
            case 1: z=a-b; break;
            case 2: z=a*b; break;
            case 3: z=std::min(a,b); break;
            case 4: z=std::max(a,b); break;
            case 5: z=-a; break;
            case 6: z=clip(a); break;
            case 7: z=sign(a); break;
            case 8: z=grid(a,3); break;
            case 9: z=std::abs(a); break;
            case 10: z=(a>=.5); break;
            case 11: z=(a>0)-(a<0); break;
        }
        return std::clamp(z,-2.,2.);
    }
};
struct Program {
    int input=0,route=0,len=1;
    std::array<Gate,L> tape{};
    double value(double x,double y,double X,double Y,double w,double b,
                 double f,double m,double u,double lag) const {
        double r[P]={x,y,X,Y,X-x,Y-y,w,b,f,m,clip(u-y),lag};
        double z=r[input];
        for (int l=0;l<len;++l)
            z=tape[l].apply(z,r[tape[l].port]);
        return z;
    }
    double link(const Network &net,int j) const {
        double a=net.v[j],w=net.w[K+j];
        return route==0?a:route==1?-a:route==2?w:sign(w);
    }
};
struct Phase {
    Row link{},push{},plus{};
    double d;
    Phase(const Program &p,const Network &n,const Data &a,double t):d(t-n.out) {
        for (int j=0;j<H;++j) {
            link[j]=p.link(n,j);
            push[j]=a.s*link[j]*d;
            plus[j]=grid(n.u[j]+push[j],a.m);
        }
        plus[H]=1;
    }
    void propose(Network &n,const Data &a,const Sample &ex,const Program &p) const {
        for (int j=0;j<H;++j) {
            for (int i=0;i<I;++i) {
                int k=I*j+i;
                n.step[k]=a.s*p.value(ex.x[i],n.h[j],ex.x[i],plus[j],n.w[k],
                                     link[j],push[j],n.mem[k],n.u[j],n.old[j]);
            }
        }
        for (int j=0;j<J;++j)
            n.step[K+j]=a.s*p.value(n.h[j],n.out,plus[j],ex.target,n.w[K+j],
                                      1,d,n.mem[K+j],n.raw,n.prev);
    }
};
}
