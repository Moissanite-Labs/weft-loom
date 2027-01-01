// Fixed-rate SphereMap v4 decoder with the W80 and residual extensions.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <random>
#include <stdexcept>
#include <utility>
#include <vector>

namespace sm4 {
using Byte = std::uint8_t;
using Word = std::uint16_t;
using Block = std::array<double,64>;
using Codes = std::array<Byte,64>;
using Bytes = std::vector<Byte>;
using Matrix = std::vector<double>;
constexpr double tau = 6.283185307179586476925286766559;
inline void check(bool ok) {
    if (!ok) throw std::invalid_argument("sm4: invalid input");
}
inline Codes unpack(const Byte* raw, std::size_t len, int b) {
    check(raw && b>=2 && b<=5 && len==8*std::size_t(b));
    Codes ids{};
    unsigned u=0;
    int k=0;
    for (Byte& i: ids) {
        if (k<b) {
            u |= unsigned(*raw++)<<k;
            k+=8;
        }
        i=Byte(u&((1<<b)-1));
        u>>=b;
        k-=b;
    }
    return ids;
}

inline void hadamard(Block& a) {
    for (int h=1; h<64; h*=2) {
        for (int j=0; j<64; j+=2*h) {
            for (int i=j; i<j+h; ++i) {
                double x=a[i], y=a[i+h];
                a[i]=x+y;
                a[i+h]=x-y;
            }
        }
    }
    for (double& x: a) x*=.125;
}
inline std::vector<Block> signs(std::size_t cols, std::uint32_t seed) {
    std::mt19937 rng(seed);
    std::vector<Block> d(cols/64);
    for (auto& a: d)
        for (auto& x: a) x=(rng()&1) ? 1. : -1.;
    return d;
}
inline double gain(Word header, int f) {
    int e=(header>>f)&31;
    check(e!=31);
    int m=(header&((1<<f)-1))+(e ? 1<<f : 0);
    return std::ldexp(double(m),std::max(1,e)-15-f);
}

struct Ring { int offset, count; double radius, phase; };
struct Book {
    Matrix level, mids;
    std::vector<Ring> rings;
    std::vector<std::array<double,2>> xy;
    Book(Matrix positive, std::vector<int> counts, Matrix radii) {
        for (auto it=positive.rbegin(); it!=positive.rend(); ++it) level.push_back(-*it);
        level.insert(level.end(),positive.begin(),positive.end());
        for (std::size_t i=1; i<level.size(); ++i)
            mids.push_back(.5*(level[i-1]+level[i]));
        constexpr int half[]={0,0,1,1,0,0,0,1,0,0};
        for (std::size_t j=0; j<counts.size(); ++j) {
            double phase=half[j]*.5;
            rings.push_back({int(xy.size()),counts[j],radii[j],phase});
            for (int i=0; i<counts[j]; ++i) {
                double t=(i+phase)*(tau/counts[j]);
                xy.push_back({radii[j]*std::cos(t),radii[j]*std::sin(t)});
            }
        }
    }
};
inline const Book& book(int b) {
    static const Book two({.45278003,1.51041761},{6,10},{.7462182,1.81796619});
    static const Book three({.24509418,.75600528,1.34390928,2.15194570},
        {4,10,15,18,17},{.29244301,.73213829,1.22113134,1.79710536,2.58170160});
    static const Book four({.12841796875,.387939453125,.65673828125,.9423828125,
        1.255859375,1.6181640625,2.068359375,2.732421875},
        {6,13,19,25,30,33,35,36,33,26},{.20126356,.44618931,.68848744,.93723791,
        1.19902336,1.47959842,1.78969132,2.14976136,2.59785674,3.23899265});
    check(b>=2 && b<=4);
    return b==2 ? two : b==3 ? three : four;
}
inline Block decode_codes(const Codes& ids, int b, bool polar) {
    const Book& t=book(b);
    Block c{};
    if (!polar) {
        for (int i=0; i<64; ++i) c[i]=t.level.at(ids[i]);
    } else {
        for (int i=0; i<64; i+=2) {
            auto v=t.xy.at(ids[i]+(int(ids[i+1])<<b));
            c[i]=v[0];
            c[i+1]=v[1];
        }
    }
    return c;
}
} // namespace sm4

#include <cstring>
namespace sfg {
using namespace sm4;
inline Block spherical(const Byte *p, int bits) {
    constexpr double radii[]={.83,1.72,2.68};
    constexpr double delta[]={-.492,-.151,.151,.492};
    Block out{};
    for (int i=0; i<16; ++i) {
        check(p[i]<240);
        int a=p[i]%80, count=0;
        if (a>=40) ++a;
        for (int j=0; j<4; ++j) {
            int sign=a%3-1;
            a/=3;
            out[4*i+j]=sign;
            count+=std::abs(sign);
        }
        for (int j=4*i; j<4*i+4; ++j) {
            out[j]*=radii[p[i]/80]/std::sqrt(count);
            if (bits==3) out[j]+=((p[16+j/8]>>(j%8))&1) ? .255 : -.255;
            if (bits==4) out[j]+=delta[(p[16+j/4]>>(2*(j%4)))&3];
        }
    }
    return out;
}
template<typename T> inline T load(const Byte *p) {
    T v{};
    std::memcpy(&v,p,sizeof(v));
    return v;
}
// Called for validated host blobs in a CRC-checked replay frame.
// The Python host checks each inner digest before emitting that frame.
inline Matrix decode(const Byte *p, std::size_t size, unsigned rows, unsigned cols) {
    check(size>=320 && !std::memcmp(p,"SFG1",4));
    int bits=p[4], family=p[5];
    check(bits>=2 && bits<=4 && family<3 && p[6]<=1 && p[7]==64);
    check(rows && cols && cols%64==0 && rows<=4096 && cols<=4096);
    unsigned groups=rows*(cols/64);
    check(size==320+cols+groups*(2+8*bits) && load<std::uint32_t>(p+8)==rows &&
          load<std::uint32_t>(p+12)==cols && load<std::uint64_t>(p+16)==size-64);
    auto d=signs(cols,20261227);
    Matrix w(static_cast<std::size_t>(rows)*cols);
    auto meta=p+320+cols, codes=meta+2*groups;
    for (unsigned i=0; i<groups; ++i) {
        Word m=load<Word>(meta+2*i);
        const double scale=gain(m,9);
        int mode=m>>14;
        check(family==1 || !mode);
        auto data=codes+i*8*bits;
        Block v{};
        if (!family) {
            v=spherical(data,bits);
        } else {
            auto ids=unpack(data,8*std::size_t(bits),bits);
            if (family==1) {
                v=decode_codes(ids,bits,mode>=2);
            } else {
                for (int j=0; j<64; ++j) {
                    auto a=p+64+(j%2)*4;
                    v[j]=double(load<float>(a+8*ids[j&~1]))+
                         load<float>(a+8*((1<<bits)+ids[j|1]));
                }
            }
        }
        bool rotate=family==0 || (mode&1);
        if (rotate) hadamard(v);
        for (int j=0; j<64; ++j) {
            int e=load<std::int8_t>(p+320+((64*i+j)%cols));
            check(e>=-6 && e<=6 && std::isfinite(v[j]));
            double z=rotate ? v[j]*d[i%d.size()][j] : v[j];
            w[64*i+j]=std::ldexp(scale*z,e);
            check(std::abs(w[64*i+j])<=65504);
        }
    }
    return w;
}
} // namespace sfg
