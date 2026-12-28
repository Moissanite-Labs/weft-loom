// Independent replay from packed SFB1 panels to integer decisions.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <limits>
#include <numeric>
#include <stdexcept>
#include <vector>

#include "packed.hpp"

namespace braid {
using I = std::int64_t;
using Vec = std::vector<double>;
using Ids = std::vector<int>;
using Scores = std::array<I, 4>;
using Phases = std::array<Scores, 2>;
constexpr int batch=32, depth=8, grid=1 << depth, hot=8;
static_assert(sizeof(double)==8 && std::numeric_limits<double>::is_iec559);
void check(bool ok) {
    if (!ok) throw std::runtime_error("invalid fixture or broken invariant");
}
std::uint32_t crc(const unsigned char *p, std::size_t n) {
    std::uint32_t v = 0xffffffffu;
    while (n--) {
        v ^= *p++;
        for (int k=0; k<8; ++k) v=(v>>1)^((v&1)?0xedb88320u:0u);
    }
    return ~v;
}
struct Case {
    int n;
    Vec x, edges, starts, router, up, down, bank;
    explicit Case(const char *path) {
        std::ifstream f(path, std::ios::binary);
        std::uint32_t head[3]{};
        f.read(reinterpret_cast<char*>(head), sizeof(head));
        check(f.good() && head[0]==0x31424653 && head[1]>=64 && head[1]<=2048 &&
              (head[1] & (head[1]-1))==0);
        n = static_cast<int>(head[1]);
        check(n>=0 && n<=2048);
        const std::size_t size = static_cast<std::size_t>(n)*66+batch+64+128*64+64*128+5*4*64;
        f.seekg(0,std::ios::end);
        const std::streamoff count = f.tellg()-std::streamoff(sizeof(head));
        check(count>0 && static_cast<std::size_t>(count)>size*8 &&
              static_cast<std::size_t>(count)<size*8+11000);
        f.seekg(sizeof(head));
        sm4::Bytes frame(static_cast<std::size_t>(count));
        f.read(reinterpret_cast<char*>(frame.data()),count);
        check(f.good() && crc(frame.data(),static_cast<std::size_t>(count))==head[2]);
        Vec payload(size);
        std::memcpy(payload.data(),frame.data(),size*8);
        auto cursor=frame.data()+size*8;
        auto end=frame.data()+count;
        auto append = [&](Vec &v, unsigned rows, unsigned cols) {
            check(end-cursor>=320);
            auto bytes=sfg::load<std::uint64_t>(cursor+16);
            check(bytes<=std::uint64_t(end-cursor-64));
            auto matrix=sfg::decode(cursor,64+bytes,rows,cols);
            v.insert(v.end(),matrix.begin(),matrix.end());
            cursor+=64+bytes;
        };
        for (double v : payload) check(std::isfinite(v) && std::abs(v)<=4096);
        auto i = payload.begin();
        auto take = [&](std::size_t count) {
            Vec part(i,i+count);
            i += count;
            return part;
        };
        x=take(static_cast<std::size_t>(n)*64); edges=take(static_cast<std::size_t>(n)*2);
        starts=take(batch); router=take(64);
        up=take(128*64); down=take(64*128); bank=take(5*4*64);
        append(router,1,64); append(up,128,64); append(down,64,128);
        check(i==payload.end() && cursor==end);
        for (const Vec *idx : {&edges, &starts})
            for (double v : *idx) check(v>=0 && v<n && v==std::floor(v));
    }
    const double *row(int i) const { return x.data()+static_cast<std::size_t>(i)*64; }
};
double dot(const double *a, const double *b, int count) {
    return std::inner_product(a, a+count, b, 0.);
}
struct Paths {
    Ids ids;
    int bad = 0;
    Paths(const Case &c, bool fast, bool approximate) : ids(c.n) {
        std::iota(ids.begin(), ids.end(), 0);
        Ids edge(c.n);
        for (int i=0; i<c.n; ++i) {
            double ref=dot(c.row(i),c.router.data(),64);
            double q=dot(c.row(i),c.router.data()+64*approximate,64);
            check(q!=0 && ref!=0);
            bad += (q>0)!=(ref>0);
            edge[i]=static_cast<int>(c.edges[2*static_cast<std::size_t>(i)+(q>0)]);
        }
        int hops=c.n/2+3;
        if (!fast) {
            while (hops--) for (int &i : ids) i=edge[i];
        } else {
            while (hops) {
                if (hops&1) for (int &i : ids) i=edge[i];
                hops >>= 1;
                if (hops) {
                    Ids next(c.n);
                    for (int i=0; i<c.n; ++i) next[i]=edge[edge[i]];
                    edge.swap(next);
                }
            }
        }
    }
};
Vec transport(const Case &c, int start, int dest) {
    Vec h(64);
    const double *a=c.row(start), *b=c.row(dest);
    double lag=(start-dest)/64.;
    for (int k=0; k<64; k+=2) {
        double w=(k/2+1)/32., r=std::exp(-std::abs(lag)*w*w/16);
        double u=r*std::cos(lag*w), v=r*std::sin(lag*w);
        h[k]=a[k]+(u*b[k]-v*b[k+1])+.5*(dest%5==k%5);
        h[k+1]=a[k+1]+(v*b[k]+u*b[k+1])+.5*(dest%5==(k+1)%5);
    }
    return h;
}
Scores project(const Case &c, int start, int dest, int owner, bool packed, bool resident) {
    Vec h=transport(c,start,dest), u(128), y(64);
    for (int j=0; j<128; ++j)
        u[j]=std::tanh(dot(h.data(),c.up.data()+8192*packed+64*j,64));
    for (int j=0; j<64; ++j)
        y[j]=std::tanh(dot(u.data(),c.down.data()+8192*packed+128*j,128));
    std::array<std::array<double,4>,5> bank{};
    for (int g=0; g<5; ++g) {
        if (resident && g!=0 && g!=owner+1) continue;
        for (int j=0; j<4; ++j) bank[g][j]=dot(y.data(),c.bank.data()+256*g+64*j,64);
    }
    Scores out{};
    for (int j=0; j<4; ++j)
        out[j]=std::llrint(1024*(bank[0][j]+bank[owner+1][j]+1.7*h[j]));
    return out;
}
// The identity subspace selects 8 coordinates of the frozen prefix.
Phases attention(const Case &c, int start, bool packed) {
    Phases out{};
    Vec q(16), score(c.n);
    for (int phase=0; phase<2; ++phase) {
        auto x=c.row(start);
        for (int j=0; j<16; ++j) q[j]=x[32+j]+(2*phase-1)*.3*x[48+j];
        for (int i=0; i<c.n; ++i)
            score[i]=dot(q.data(), c.row(i), packed && i<c.n-hot ? 8 : 16);
        double peak=*std::max_element(score.begin(),score.end());
        double total=0;
        for (auto &s : score) { s=std::exp((s-peak)/4); total+=s; }
        for (int j=0; j<4; ++j) {
            double sum=0;
            for (int i=0; i<c.n; ++i) {
                auto v=c.row(i)+16+j;
                sum+=score[i]*(v[0]+(packed && i<c.n-hot ? 0 : v[8]));
            }
            out[phase][j]=std::llrint(1024*std::sqrt(c.n)/6*(sum/total));
        }
    }
    return out;
}
I distance(const Scores &a, const Scores &b) {
    I d=0;
    for (int j=0; j<4; ++j) d=std::max(d,std::abs(a[j]-b[j]));
    return d;
}
struct Decision {
    int top, used;
    I gap, tail;
};
Decision run(const Scores &m, const Phases &kv, bool adaptive, I bound) {
    Scores state{};
    for (int t=2; t<=depth; t+=2) {
        Scores old=state;
        for (const auto &phase : kv)
            for (int j=0; j<4; ++j)
                state[j]=state[j]/2+grid*(m[j]+2*phase[j]);
        I scale=1 << (depth-t);
        I drift=distance(old,state)*(scale-1);
        check(drift%(3*scale)==0);
        I tail=drift/(3*scale);
        Scores ordered=state;
        std::sort(ordered.begin(),ordered.end());
        I gap=ordered[3]-ordered[2];
        if (t==depth || (adaptive && gap>2*(tail+bound))) {
            int top=static_cast<int>(std::max_element(state.begin(),state.end())-state.begin());
            return {top,t,gap,tail};
        }
    }
    throw std::logic_error("bad depth");
}
void evaluate(const Case &c) {
    Paths exact(c,false,false), accelerated(c,true,false), broken(c,true,true);
    check(exact.ids==accelerated.ids);
    std::vector<Phases> full, compact;
    std::vector<Scores> dense;
    for (int i : c.starts) {
        full.push_back(attention(c,i,false));
        compact.push_back(attention(c,i,true));
        dense.push_back(project(c,i,exact.ids[i],exact.ids[i]%4,false,false));
    }
    for (bool guard : {false,true}) for (int mask=0; mask<16; ++mask) {
        bool a=mask&1, b=mask&2, fast=mask&4, d=mask&8;
        const Paths &p = fast ? ((a && !guard) ? broken : accelerated) : exact;
        for (int k=0; k<batch; ++k) {
            int i=static_cast<int>(c.starts[k]), dest=p.ids[i], owner=dest%4;
            if (fast && d && !guard && owner<2) owner^=1;
            Scores m=project(c,i,dest,owner,a,d);
            const Phases &kv=d ? compact[k] : full[k];
            I eq=distance(m,dense[k]);
            I ek=std::max(distance(kv[0],full[k][0]),distance(kv[1],full[k][1]));
            I bound=0;
            for (int t=0; t<depth; ++t) bound=bound/2+grid*(eq+2*ek);
            Decision dec=run(m,kv,b,guard ? bound : 0);
            bool retry=guard && bound!=0 && dec.gap<=2*(dec.tail+bound);
            int top=retry ? run(dense[k],full[k],false,0).top : dec.top;
            std::cout<<top<<' '<<dest<<' '<<owner<<' '<<dec.used<<' '<<retry<<' '
                     <<dec.top<<' '<<dec.gap<<' '<<dec.tail<<' '<<bound<<' '
                     <<eq<<' '<<ek<<' '<<p.bad<<'\n';
        }
    }
}
} // namespace braid

int main(int argc, char **argv) {
    try {
        braid::check(argc>=2);
        for (int i=1; i<argc; ++i) braid::evaluate(braid::Case(argv[i]));
    } catch (const std::exception &e) {
        std::cerr<<e.what()<<'\n';
        return 2;
    }
}
