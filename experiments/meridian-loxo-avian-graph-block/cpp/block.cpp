#include "graph.hpp"
#include <cmath>
#include <cstddef>

using graph::Id;
using std::size_t;

namespace {
struct Pair {
    double c,s;
    Pair(double t, double beta, double w, bool two_way) {
        const double gain=std::exp(-beta*beta*(two_way ? std::abs(t) : t));
        c=gain*std::cos(w*t);
        s=gain*std::sin(w*t);
    }
    void apply(double u, double v, double& a, double& b) const {
        a=c*u-s*v;
        b=s*u+c*v;
    }
    void back(double u, double v, double& a, double& b) const {
        a=c*u+s*v;
        b=-s*u+c*v;
    }
};

// theta packs beta, omega, gate vector, gate bias, 5 x d projection.
// The backward pass recomputes the gates and edge factors. No per-edge tape.
template<bool Back>
void layer(size_t n, size_t d, size_t k, double unit, const Id* src, const double* x,
           const double* f, const double* ok, const double* p, double* out,
           const double* g, double* dp, double* df) {
    const size_t q=2*d+1;
    const double inv=1.0/static_cast<double>(k);
    if constexpr (Back) {
        std::fill_n(dp, q+5*d, 0.);
        std::fill_n(df, 5*n, 0.);
        std::copy_n(g, n*d, out);
    }
    for (size_t i=0; i<n; ++i) {
        const size_t z=i*d;
        double logit=p[2*d];
        for (size_t j=0; j<d; ++j) logit+=x[z+j]*p[d+j];
        const double s=.5+.5*std::tanh(.5*logit);
        double ds=0;
        for (size_t j=0; j<d; ++j) {
            double dot=0;
            for (size_t a=0; a<5; ++a) dot+=f[5*i+a]*p[q+a*d+j];
            const double v=std::tanh(dot);
            if constexpr (Back) {
                ds+=g[z+j]*v;
                const double dv=g[z+j]*ok[i]*s*(1.-v*v);
                for (size_t a=0; a<5; ++a) {
                    dp[q+a*d+j]+=dv*f[5*i+a];
                    df[5*i+a]+=dv*p[q+a*d+j];
                }
            } else {
                out[z+j]=x[z+j]+ok[i]*s*v;
            }
        }
        if constexpr (Back) {
            ds*=ok[i]*s*(1.-s);
            dp[2*d]+=ds;
            for (size_t j=0; j<d; ++j) {
                dp[d+j]+=ds*x[z+j];
                out[z+j]+=ds*p[d+j];
            }
        }
        for (size_t r=0; r<k; ++r) {
            const Id source=src[i*k+r];
            if (source<0) continue;
            const double t=(static_cast<double>(i)-source)/unit;
            for (size_t h=0; h<d/2; ++h) {
                const size_t a=source*d+2*h, b=z+2*h;
                const Pair rot(t,p[h],p[d/2+h],true);
                double u,v;
                rot.apply(x[a],x[a+1],u,v);
                if constexpr (Back) {
                    const double gu=g[b]*inv, gv=g[b+1]*inv;
                    double gx,gy;
                    rot.back(gu,gv,gx,gy);
                    out[a]+=gx;
                    out[a+1]+=gy;
                    dp[h]-=2*p[h]*std::abs(t)*(gu*u+gv*v);
                    dp[d/2+h]+=t*(gv*u-gu*v);
                } else {
                    out[b]+=inv*u;
                    out[b+1]+=inv*v;
                }
            }
        }
    }
}
}

extern "C" {
void lo(size_t n, size_t d, const double* x, const double* t, const double* p,
        double* y, const double* g, double* dx, double* dt, double* dp) {
    if (g) std::fill_n(dp,d,0.);
    for (size_t i=0; i<n; ++i) {
        if (g) dt[i]=0;
        for (size_t h=0; h<d/2; ++h) {
            const size_t z=i*d+2*h;
            const double b=p[h], w=p[d/2+h];
            const Pair rot(t[i],b,w,false);
            rot.apply(x[z],x[z+1],y[z],y[z+1]);
            if (g) {
                rot.back(g[z],g[z+1],dx[z],dx[z+1]);
                const double radial=y[z]*g[z]+y[z+1]*g[z+1];
                const double angular=y[z]*g[z+1]-y[z+1]*g[z];
                dt[i]+=w*angular-b*b*radial;
                dp[h]-=2*b*t[i]*radial;
                dp[d/2+h]+=t[i]*angular;
            }
        }
    }
}

void block(size_t n, size_t d, size_t k, double unit, const Id* src, const double* x,
           const double* f, const double* ok, const double* p, double* out,
           const double* g, double* dp, double* df) {
    if (g) layer<true>(n,d,k,unit,src,x,f,ok,p,out,g,dp,df);
    else layer<false>(n,d,k,unit,src,x,f,ok,p,out,nullptr,nullptr,nullptr);
}

// Integrated inference, including the exact prefix, in one call.
void word_block(size_t n, size_t d, size_t k, double unit, const Id* src,
                const double* x, const Id* steps, const double* ok, const double* p,
                Id* exact, double* features, double* out) {
    graph::prefix(n,5,steps,exact);
    for (size_t i=0; i<n*5; ++i) features[i]=(exact[i]-2)*0.5;
    layer<false>(n,d,k,unit,src,x,features,ok,p,out,nullptr,nullptr,nullptr);
}
void scan(size_t n, size_t d, const Id* u, Id* z) { graph::prefix(n,d,u,z); }
void carry(size_t n, const Id* u, Id* y) { graph::digits(n,u,y); }
void syndrome(size_t m, size_t n, const Id* e, const Id* x, Id* b) {
    graph::boundary(m,n,e,x,b);
}
void pointers(size_t n, std::uint64_t h, const Id* u, Id* y, Id* a, Id* b) {
    graph::jump(n,h,u,y,a,b);
}
}


// Optional decode read. Store only K, with V equal to a fixed quarter turn of K.
extern "C" void read_tied(size_t d, size_t m, const Id* rows, const double* keys,
                          const double* query, double* y) {
    std::fill_n(y,d,0.);
    double high=0., mass=0.;
    for (size_t i=0; i<m; ++i) {
        const double* row=keys+rows[i]*d;
        double logit=0.;
        for (size_t j=0; j<d; ++j) logit+=query[j]*row[j];
        logit/=std::sqrt(static_cast<double>(d));
        const double next=i==0 ? logit : std::max(high,logit);
        const double keep=i==0 ? 0. : std::exp(high-next);
        const double w=std::exp(logit-next);
        high=next;
        mass=mass*keep+w;
        for (size_t j=0; j<d; j+=2) {
            y[j]=y[j]*keep-w*row[j+1];
            y[j+1]=y[j+1]*keep+w*row[j];
        }
    }
    for (size_t j=0; j<d; ++j) y[j]/=mass;
}
