#pragma once
#include "learn.hpp"
#include "codec.hpp"
#include <fstream>

namespace meridian {
using Bytes=std::vector<unsigned char>;
constexpr double grid=1048576;
constexpr double scale=grid*grid;
inline Real rtn(const Real& w,int b,double mx=0) {
    for(double x:w) mx=std::max(mx,std::abs(x));
    const double unit=mx/((1<<(b-1))-1);
    Real out=w;
    if(unit>0) for(double& x:out) x=unit*std::round(x/unit);
    return out;
}
// The fixed point grid makes deployed dot products exact even after unpacking.
inline void snap(Weights& w) {
    for(double& x:w.embedding) x=std::round(x*grid)/grid;
    double bound=0;
    for(double& x:w.head) {
        x=std::round(x*grid)/grid;
        bound+=std::abs(x);
    }
    require(bound<4096,"accumulator range");
}
inline void put32(Bytes& buf,uint32_t val) {
    for(int j=0;j<4;++j) buf.push_back(static_cast<unsigned char>(val>>(8*j)));
}
inline uint32_t get32(const Bytes& buf,size_t& pos) {
    uint32_t val=0;
    for(int j=0;j<4;++j) val|=uint32_t(buf.at(pos++))<<(8*j);
    return val;
}
inline Bytes encode(const Machine& m,const Weights& w,const codec::Packed& packed) {
    Bytes buf={'M','R',1,static_cast<unsigned char>(m.t)};
    auto fixed=[&](const Real& values) {
        for(double x:values) {
            require(std::abs(x)<2048 && x*grid==std::round(x*grid),"checkpoint precision");
            put32(buf,static_cast<uint32_t>(static_cast<int64_t>(x*grid)));
        }
    };
    fixed(w.head);
    if(packed.bytes.empty()) fixed(w.embedding);
    else buf.insert(buf.end(),packed.bytes.begin(),packed.bytes.end());
    put32(buf,0);
    uint32_t sum=codec::detail::checksum({buf});
    buf.resize(buf.size()-4);
    put32(buf,sum);
    return buf;
}
inline Weights load(const Machine& m,const Bytes& buf,int bits) {
    require(buf.size()>=size_t(8+4*m.d) && buf[0]=='M' && buf[1]=='R' &&
            buf[2]==1 && buf[3]==m.t,"model header");
    size_t end=buf.size()-4,tail=end;
    require(get32(buf,tail)==codec::detail::checksum({buf}),"model checksum");
    size_t pos=4;
    Weights w(m);
    auto fixed=[&](Real& values) {
        for(double& x:values) {
            uint32_t c=get32(buf,pos);
            x=(c>=2147483648u ? double(c)-4294967296. : double(c))/grid;
        }
    };
    fixed(w.head);
    if(bits==0) {
        fixed(w.embedding);
        require(pos==end,"model length");
    } else {
        codec::Packed p{Bytes(buf.begin()+pos,buf.begin()+end)};
        require(p.bytes.at(2)==bits,"model rate");
        w.embedding=codec::unpack(p);
        require(int(w.embedding.size())==m.v*m.k*m.d,"model dimension");
    }
    snap(w);
    return w;
}
inline void write_file(const std::string& file,const Bytes& buf) {
    std::ofstream out(file,std::ios::binary);
    out.write(reinterpret_cast<const char*>(buf.data()),buf.size());
    require(bool(out),"write model");
}
inline Bytes read_file(const std::string& file) {
    std::ifstream in(file,std::ios::binary);
    require(bool(in),"read model");
    return Bytes(std::istreambuf_iterator<char>(in),std::istreambuf_iterator<char>());
}
inline int64_t units(double x) {
    require(std::isfinite(x) && x*scale==std::round(x*scale),"not fixed point");
    return int64_t(x*scale);
}
struct Margin {
    double gap=1e9,eps=0;
    int wrong=0,ties=0,token=-1,other=-1;
    std::string errors;
    Margin(const Machine& m,const Real& z,const Real& q,const Word& reference) {
        Word r=decode(m,q);
        for(int i=0;i<m.v;++i) {
            int goal=reference[i];
            if(r[i]!=goal) {
                ++wrong;
                errors+=std::to_string(i)+"/"+std::to_string(goal)+"/"+std::to_string(r[i])+" ";
            }
            int winners=0;
            for(int a=0;a<m.k;++a) {
                int j=i*m.k+a;
                eps=std::max(eps,std::abs(z[j]-q[j]));
                winners+=q[j]==q[i*m.k+r[i]];
                double d=q[i*m.k+goal]-q[j];
                if(a!=goal && d<gap) {gap=d;token=i;other=a;}
            }
            ties+=(winners>1);
        }
    }
};
// Guard certification needs only the floating model and the packed image.
inline void guard(const Machine& m,const Real& z,const Real& q) {
    Word r=decode(m,z);
    Margin original(m,z,z,r),test(m,z,q,r);
    require(original.gap>2*test.eps && test.wrong==0,"margin guard");
}
} // namespace meridian
