#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <numeric>
#include <stdexcept>
#include <vector>

namespace lab {
using U = std::uint64_t;
struct Rng {
    U state;
    U draw() {
        U z = (state += 0x9e3779b97f4a7c15ULL);
        z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
        z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
        return z ^ (z >> 31);
    }
    int pick(int k) { return int(draw() % k); }
    int bit() { return pick(2)*2-1; }
    double sym() { return (int(draw() >> 40) - 8388608) / 8388608.; }
    template<class A> void shuffle(A& a) {
        for (int i=int(a.size()); i>1; --i) std::swap(a[i-1],a[pick(i)]);
    }
};
inline U stream(int seed,int tag) {
    Rng rng{(U(seed)<<32) + U(tag)};
    return rng.draw();
}
constexpr int D=9, H=12, I=D+1, J=H+1, K=I*H, E=K+J;
constexpr int N=768, T=256;
using Input=std::array<double,I>;
using Row=std::array<double,J>;
using Edges=std::array<double,E>;
inline double clip(double a) { return std::clamp(a,-1.,1.); }
inline double sign(double a) { return a>=0 ? 1. : -1.; }
// Uniform grid of odd numerators, upward midpoint ties. m=0 is the real box.
inline double grid(double a,int m) {
    a=clip(a);
    if (!m) return a;
    if (m==1) return sign(a);
    return (2*int((a*m+(m+1))*.5)-m)/double(m);
}
struct Sample { Input x; double target; };
struct Data {
    std::array<Sample,N> train;
    std::array<std::array<Sample,T>,3> test;
    int task, m, seed;
    bool direct;
    double s;
    Data(int seed_,int kind,int bits,bool direct_) :
        task(kind),m((1<<bits)-1),seed(seed_),direct(direct_),s(kind==3?.25:1.) {
        Rng setup{stream(seed,0)};
        std::array<int,D> p;
        std::iota(p.begin(),p.end(),0);
        setup.shuffle(p);
        Input orient;
        for (auto &v:orient) v=setup.bit();
        // Every binary vector occurs on one side only. Keep complements together.
        if (task==3) {
            std::array<int,T> pairs;
            std::iota(pairs.begin(),pairs.end(),0);
            setup.shuffle(pairs);
            std::array<Sample,T> epoch;
            for (int k=0;k<T;++k) for (int b=0;b<2;++b) {
                Input x;
                for (int i=0;i<D;++i) x[i]=(((pairs[k]>>i)&1)^b)*2-1;
                x[D]=1;
                double sum=0;
                for (int i=0;i<5;++i) sum+=orient[i]*x[p[i]];
                auto &part=k<T/2 ? epoch : test[0];
                part[2*(k%(T/2))+b]={x,sign(sum)};
            }
            setup.shuffle(test[0]);
            for (int off=0;off<N;off+=T) {
                setup.shuffle(epoch);
                std::copy(epoch.begin(),epoch.end(),train.begin()+off);
            }
        } else {
            auto generate=[&](auto& dest, int length, int tag) {
                Rng r{stream(seed,tag)};
                for (auto &ex:dest) {
                    Input &x=ex.x;
                    if (task==2) {
                        for (int i=0;i<D;++i) x[i]=r.bit();
                        ex.target=x[p[0]]*orient[0];
                        for (int t=1;t<length;++t)
                            for (int i=0;i<D;++i) x[i]=(15*x[i]+r.sym())/16;
                    } else {
                        ex.target=orient[0];
                        for (int i=0;i<D;++i) {
                            double z=r.sym();
                            x[p[i]]=i<3 ? sign(z)*(.75+.25*std::abs(z)) : .125*z;
                            if (i<3) ex.target*=sign(z);
                        }
                    }
                    x[D]=1;
                }
            };
            generate(train,8,task==2?11:21);
            for (int j=0;j<(task==2?3:1);++j)
                generate(test[j],8<<j,(task==2?12:22)+j);
        }
    }
};
struct Network {
    Edges master{},w{},mem{},step{};
    Row v{},u{},h{},old{};
    double raw=0,out=0,prev=0;
    Rng drops;
    explicit Network(const Data &a) : drops{stream(a.seed,32)} {
        Rng r{stream(a.seed,30)};
        for (int k=0;k<E;++k) {
            master[k]=r.sym()*.5;
            w[k]=grid(master[k],a.m);
            if (a.direct) master[k]=w[k];
        }
        for (int j=0;j<H;++j) v[j]=r.bit();
        h[H]=old[H]=1;
    }
    void forward(const Input &x,const Data &a) {
        raw=w[K+H];
        for (int j=0;j<H;++j) {
            double z=0;
            for (int i=0;i<I;++i) z+=w[j*I+i]*x[i];
            u[j]=a.s*z;
            h[j]=grid(u[j],a.m);
            raw+=w[K+j]*h[j];
        }
        raw*=a.s;
        out=grid(raw,a.m);
    }
    void commit(const Data &a,double rate) {
        for (int k=0;k<E;++k) {
            if (a.task==4 && drops.pick(5)<2) continue;
            mem[k]=grid(step[k],a.m);
            master[k]=clip(master[k]+rate*step[k]);
            w[k]=grid(master[k],a.m);
            if (a.direct) master[k]=w[k];
        }
        old=h;
        prev=out;
    }
    int score(const Data &a,int j,int size) {
        int hit=0;
        for (int t=0;t<size;++t) {
            const Sample &ex=a.test[j][t];
            forward(ex.x,a);
            hit+=sign(out)==ex.target;
        }
        return hit;
    }
};
}
