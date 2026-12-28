#pragma once
#include "deploy.hpp"
#include "data.hpp"
namespace meridian {
template<class F> void rejects(F test) {
    try { test(); } catch(const std::exception&) { return; }
    throw std::runtime_error("accepted damaged input");
}
inline double differences(const Machine& m,const Words& xs,const Words& ys,int seed) {
    Weights w(m,seed), g=w, scratch=w;
    Words x(xs.begin(),xs.begin()+4), y(ys.begin(),ys.begin()+4);
    double worst=0;
    for(double reg:{0.,.06}) {
        objective(m,w,x,y,.87,reg,g);
        // Probe twelve most active coordinates in each parameter block.
        for(bool head:{false,true}) {
            Real& values=head?w.head:w.embedding;
            Real deriv=head?g.head:g.embedding;
            for(int j=0;j<12;++j) {
                auto it=std::max_element(deriv.begin(),deriv.end(),
                    [](double a,double b){return std::abs(a)<std::abs(b);});
                double& a=values[it-deriv.begin()];
                constexpr double h=1.e-5;
                double old=a;
                a=old+h;
                double hi=objective(m,w,x,y,.87,reg,scratch);
                a=old-h;
                double lo=objective(m,w,x,y,.87,reg,scratch);
                a=old;
                double err=std::abs((hi-lo)/(2*h)-*it);
                require(std::isfinite(err) && err<1.e-8,"gradient check "+std::to_string(err));
                worst=std::max(worst,err);
                *it=0;
            }
        }
    }
    return worst;
}
inline void attack_checks(const Machine& m,const Bytes& buf,int bits,const Real& z) {
    for(size_t slot:{size_t(0),size_t(4),buf.size()/2,buf.size()-1}) {
        Bytes bad=buf;
        bad[slot]^=1;
        rejects([&]{load(m,bad,bits);});
    }
    Bytes bad=buf;
    bad.pop_back();
    rejects([&]{load(m,bad,bits);});
    if(bits) {
        codec::Packed packet{Bytes(buf.begin()+4+4*m.d,buf.end()-4)};
        packet.bytes.at(16)^=1;
        rejects([&]{codec::unpack(packet);});
    }
    Real q=z;
    int a=decode(m,z)[0],b=(a+1)%m.k;
    q[b]=q[a];
    rejects([&]{guard(m,z,q);});
    q[b]+=1;
    rejects([&]{guard(m,z,q);});
    auto route=decode(m,z);
    for(int id:{-1,m.v}) {
        rejects([&]{streaming(m,route,{id});});
        rejects([&]{batch(m,route,{id});});
    }
    rejects([&]{train(m,0,{Word(17)},{Word(1)},true);});
    rejects([&]{train(m,0,Words(201),Words(201),true);});
}
inline void stress(const Machine& m,const Corpus& c,const Word& route) {
    auto id=[&](int j) {
        auto it=std::find(c.symbol.begin(),c.symbol.end(),j);
        require(it!=c.symbol.end(),"missing symbol");
        return int(it-c.symbol.begin());
    };
    Word x;
    if(m.t==Decimal) {
        x.assign(8192,id(90));
        x[0]=id(91);
        Word want(8193);
        want.back()=1;
        require(c.answer(x)==want,"long carry target");
    } else {
        // Alternate 0->1 and 1->0 for a full length pointer chase.
        for(int i=0;i<8192;++i)
            x.push_back(id(m.t==Pointer ? 3*(i%2) : m.t==Symmetric ? 4*(i%2) :
                           std::array{0,3,1}[i%3]));
        if(m.t==Symmetric)
            require(streaming(m,route,{id(0),id(4)})!=streaming(m,route,{id(4),id(0)}),"commuted");
        if(m.t==Boundary)
            require(streaming(m,route,{id(0),id(3),id(1)})==Word(4),"triangle");
    }
    for(size_t len:{0,1,2,7,31,511,2047,8191,8192}) {
        Word w(x.begin(),x.begin()+len),gold=c.answer(w);
        require(streaming(m,route,w)==gold && batch(m,route,w)==gold,"stress");
    }
    Word noise(64,id(m.v-1));
    require(batch(m,route,noise)==c.answer({}),"noise");
}
} // namespace meridian
