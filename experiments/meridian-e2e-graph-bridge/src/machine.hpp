#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <numeric>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

namespace meridian {
using Word = std::vector<int>;
using Real = std::vector<double>;
using Words = std::vector<Word>;
enum Task { Pointer, Symmetric, Boundary, Decimal };
inline constexpr const char* names[] = {"pointer","s5","boundary","addition"};
inline void require(bool ok, const std::string& reason) {
    if (!ok) throw std::runtime_error(reason);
}

struct Machine {
    int t,v,k,d,n,rows;
    std::vector<Word> to;
    explicit Machine(int task): t(task) {
        require(t>=0 && t<=3, "task");
        v=std::array{20,18,12,112}[t];
        k=std::array{13,12,7,20}[t];
        d=t==Decimal ? 36 : 72;
        rows=t==Pointer ? 4 : t==Symmetric ? 5 : 1;
        n=t==Boundary ? 16 : t==Decimal ? 2 : rows;
        to.resize(k, Word(n));
        std::iota(to[0].begin(), to[0].end(), 0);
        int a=1;
        if (t==Decimal) {
            for (;a<k;++a)
                for (int c=0;c<2;++c) to[a][c]=(a-1+c)/10;
        } else {
            for (int i=0;i<(t==Symmetric?5:4);++i)
                for (int j=0;j<(t==Symmetric?5:4);++j) {
                    if (t==Pointer ? i==j : i>=j) continue;
                    to[a]=to[0];
                    if (t==Pointer) to[a][i]=j;
                    if (t==Symmetric) std::swap(to[a][i],to[a][j]);
                    if (t==Boundary)
                        for (int& x: to[a]) x ^= (1<<i)|(1<<j);
                    ++a;
                }
            if (t==Symmetric) to[a++]={1,2,3,4,0};
        }
        require(a==k,"action count");
    }
    int params() const { return (v*k+1)*d; }
    int target(const Word& y, int r) const {
        return t==Boundary ? y[0]+2*y[1]+4*y[2]+8*y[3] : y[r];
    }
    int index(int token) const {
        if (token<0 || token>=v) throw std::out_of_range("token");
        return token;
    }
};
struct Stream {
    const Machine& m;
    const Word& route;
    std::array<int,5> state{0,1,2,3,4};
    Stream(const Machine& machine, const Word& decoded): m(machine), route(decoded) {
        require(int(route.size())==m.v,"route size");
        for (int a: route) require(a>=0 && a<m.k,"invalid route");
    }
    template<class Emit> void step(int id, Emit emit) {
        int a=route[m.index(id)];
        if (!a) return;
        if (m.t==Decimal) emit((a-1+state[0])%10);
        for (int i=0;i<m.rows;++i) state[i]=m.to[a][state[i]];
    }
    template<class Emit> void finish(Emit emit) const {
        if (m.t==Boundary) {
            for (int i=0;i<4;++i) emit((state[0]>>i)&1);
        } else {
            for (int i=0;i<m.rows;++i) emit(state[i]);
        }
    }
};
inline Word streaming(const Machine& m, const Word& r, const Word& x) {
    Word y;
    y.reserve(m.t==Decimal ? x.size()+1 : 5);
    auto emit=[&](int v) { y.push_back(v); };
    Stream s(m,r);
    for (int id:x) s.step(id,emit);
    s.finish(emit);
    return y;
}
// Exclusive scan. Nodes at one level have disjoint read/write sets.
using Map = std::array<uint8_t,16>;
inline Map compose(const Map& f, const Map& g, int n) {
    Map out{};
    for(int i=0;i<n;++i) out[i]=g[f[i]];
    return out;
}
inline size_t extent(size_t len) {
    size_t n=1;
    while(n<len) {
        if (n>std::numeric_limits<size_t>::max()/2) throw std::length_error("extent");
        n*=2;
    }
    return n;
}
inline Word batch(const Machine& m, const Word& r, const Word& x) {
    Stream final(m,r);
    size_t n=extent(x.size());
    Map identity{};
    std::iota(identity.begin(),identity.end(),0);
    std::vector<Map> a(n,identity);
    for (size_t i=0;i<x.size();++i) {
        const Word& f=m.to[r[m.index(x[i])]];
        std::copy(f.begin(),f.end(),a[i].begin());
    }
    for (size_t w=1;w<n;w*=2)
        for (size_t j=2*w-1;j<n;j+=2*w) a[j]=compose(a[j-w],a[j],m.n);
    for(int i=0;i<m.rows;++i) final.state[i]=a[n-1][i];
    a[n-1]=identity;
    for (size_t w=n/2;w;w/=2)
        for (size_t j=2*w-1;j<n;j+=2*w) {
            Map left=a[j-w];
            a[j-w]=a[j];
            a[j]=compose(a[j],left,m.n);
        }
    Word y;
    y.reserve(m.t==Decimal ? x.size()+1 : 5);
    if (m.t==Decimal) for(size_t i=0;i<x.size();++i) {
        int op=r[x[i]];
        if (op) y.push_back((op-1+a[i][0])%10);
    }
    final.finish([&](int v){y.push_back(v);});
    return y;
}
} // namespace meridian
