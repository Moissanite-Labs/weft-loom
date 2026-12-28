#pragma once
#include "machine.hpp"
namespace meridian {
struct Weights {
    Real embedding,head;
    explicit Weights(const Machine& m): embedding(static_cast<std::size_t>(m.v)*m.k*m.d),head(m.d) {}
    Weights(const Machine& m,int seed): Weights(m) {
        std::mt19937 g(seed*71+5021+m.t);
        std::student_t_distribution<double> noise(1.5);
        std::normal_distribution<double> init;
        for (double& x:embedding) x=.025*noise(g);
        for (double& x:head) x=.16*init(g);
    }
    void clear() {
        std::fill(embedding.begin(),embedding.end(),0);
        std::fill(head.begin(),head.end(),0);
    }
};
inline double clip(double x) { return std::clamp(x,-1.,1.); }
inline Real scores(const Machine& m,const Weights& w) {
    Real z(static_cast<std::size_t>(m.v)*m.k);
    for (int i=0;i<m.v*m.k;++i)
        for(int j=0;j<m.d;++j) z[i]+=clip(w.embedding[i*m.d+j])*w.head[j];
    return z;
}
inline Word decode(const Machine& m,const Real& z) {
    Word route(m.v);
    for(int u=0;u<m.v;++u) {
        auto start=z.begin()+static_cast<std::size_t>(u)*m.k;
        route[u]=int(std::max_element(start,start+m.k)-start);
    }
    return route;
}
inline Real softmax(const Machine& m,const Real& z,double tau) {
    Real p=z;
    for(int u=0;u<m.v;++u) {
        double* a=p.data()+u*m.k;
        double mx=*std::max_element(a,a+m.k),s=0;
        for(int j=0;j<m.k;++j) s+=a[j]=std::exp((a[j]-mx)/tau);
        for(int j=0;j<m.k;++j) a[j]/=s;
    }
    return p;
}
// Addition has one blank and at most two matching digit arcs per state.
template<class F> inline void arcs(const Machine& m,const Word& y,F f) {
    if (m.t!=Decimal) {
        for(int a=0;a<m.k;++a)
            for(int s=0;s<m.n;++s) f(s,m.to[a][s],a);
    } else {
        for(int i=0;i<int(y.size());++i) for(int c=0;c<2;++c) {
            int s=2*i+c;
            f(s,s,0);
            if (i+1==int(y.size())) continue;
            for(int b=0;b<2;++b) {
                int a=1+y[i]+10*b-c;
                if (a>0 && a<20) f(s,2*i+2+b,a);
            }
        }
    }
}
inline double likelihood(const Machine& m,const Word& x,const Word& y,
                         const Real& p,Real& dp) {
    const int n=m.t==Decimal ? 2*int(y.size()) : m.n, len=int(x.size());
    double loss=0;
    for(int r=0;r<m.rows;++r) {
        Real alpha(static_cast<std::size_t>(len+1)*n),beta(n),prev(n);
        alpha[r]=1;
        for(int i=0;i<len;++i) {
            const double* prob=&p[static_cast<std::size_t>(x[i])*m.k];
            const double* from=&alpha[static_cast<std::size_t>(i)*n];
            double* dest=&alpha[static_cast<std::size_t>(i+1)*n];
            arcs(m,y,[&](int s,int q,int a){ dest[q]+=prob[a]*from[s]; });
        }
        int goal=m.t==Decimal ? n-2+y.back() : m.target(y,r);
        double l=alpha[len*n+goal];
        if(!(l>0)) throw std::runtime_error("unreachable output");
        loss-=std::log(l)/m.rows;
        beta[goal]=-1/(l*m.rows);
        for(int i=len-1;i>=0;--i) {
            const double* prob=&p[static_cast<std::size_t>(x[i])*m.k];
            double* grad=&dp[static_cast<std::size_t>(x[i])*m.k];
            const double* from=&alpha[static_cast<std::size_t>(i)*n];
            std::fill(prev.begin(),prev.end(),0);
            arcs(m,y,[&](int s,int q,int a) {
                grad[a]+=beta[q]*from[s];
                prev[s]+=beta[q]*prob[a];
            });
            beta.swap(prev);
        }
    }
    return loss;
}
// Gap regularisation uses the model's own top two scores after warm-up.
inline double objective(const Machine& m,const Weights& w,const Words& xs,
                        const Words& ys,double tau,double reg,Weights& grad) {
    grad.clear();
    Real z=scores(m,w),p=softmax(m,z,tau),dp(p.size());
    double loss=0;
    for(size_t i=0;i<xs.size();++i) loss+=likelihood(m,xs[i],ys[i],p,dp);
    loss/=xs.size();
    for(int u=0;u<m.v;++u) {
        int start=u*m.k;
        double mean=0;
        int top=start,second=start+1;
        if(z[top]<z[second]) std::swap(top,second);
        for(int i=start;i<start+m.k;++i) {
            mean+=p[i]*dp[i];
            if(i<=start+1) continue;
            if (z[i]>z[top]) {second=top;top=i;}
            else if(z[i]>z[second]) second=i;
        }
        double gap=std::max(0.,6.-z[top]+z[second]);
        loss+=reg*gap*gap/(2*m.v);
        for(int i=start;i<start+m.k;++i) {
            double dz=p[i]*(dp[i]-mean)/(tau*xs.size());
            dz+=reg*gap*((i==second)-(i==top))/m.v;
            for(int j=0;j<m.d;++j) {
                int h=i*m.d+j;
                grad.head[j]+=dz*clip(w.embedding[h]);
                if(std::abs(w.embedding[h])<1) grad.embedding[h]=dz*w.head[j];
            }
        }
    }
    return loss;
}
struct Adam {
    Real a,b;
    explicit Adam(size_t n):a(n),b(n) {}
    void step(Real& w,const Real& g,double lr,int t) {
        double h=lr*std::sqrt(1-std::pow(.999,t))/(1-std::pow(.9,t));
        for(size_t j=0;j<w.size();++j) {
            a[j]=.9*a[j]+.1*g[j];
            b[j]=.999*b[j]+.001*g[j]*g[j];
            w[j]-=h*a[j]/(std::sqrt(b[j])+1e-10);
        }
    }
};
struct Fit { Weights w; double initial,loss; };
inline Fit train(const Machine& m,int seed,const Words& xs,const Words& ys,bool hard) {
    require(xs.size()==ys.size() && !xs.empty() && xs.size()<=200,"training size");
    for(const Word& x:xs) {
        require(!x.empty() && x.size()<=16,"training length");
        for(int u:x) m.index(u);
    }
    Weights w(m,seed),g=w;
    Adam ew(w.embedding.size()),hw(w.head.size());
    double initial=0;
    for(int epoch=1;epoch<=110;++epoch) {
        double tau=hard ? std::max(.6,1.-.01*std::max(0,epoch-60)) : 1.;
        double reg=hard && epoch>65 ? .06 : 0.;
        double loss=objective(m,w,xs,ys,tau,reg,g);
        if (epoch==1) initial=loss;
        ew.step(w.embedding,g.embedding,.014,epoch);
        hw.step(w.head,g.head,.004,epoch);
    }
    for(auto* vec:{&w.embedding,&w.head})
        for(double& x:*vec) x=std::round(x*1048576)/1048576;
    return {w,initial,objective(m,w,xs,ys,1.,0.,g)};
}
} // namespace meridian
