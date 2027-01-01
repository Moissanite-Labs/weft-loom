#pragma once
// Small CPU kernels for replay and integration. No external linear algebra library.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <numeric>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace local43 {
using Vec = std::vector<double>;
using Mat = std::vector<Vec>;
using Tensor = std::vector<Mat>;
inline void require(bool ok, const char* message) {
    if (!ok) throw std::invalid_argument(message);
}
inline void valid(const Vec& v, size_t d) {
    require(d && v.size()==d && std::all_of(v.begin(), v.end(),
            [](double x){return std::isfinite(x);}), "invalid vector");
}
inline double dot(const Vec& x, const Vec& y) {
    require(x.size()==y.size(), "dot width");
    const double a=std::inner_product(x.begin(), x.end(), y.begin(), 0.0);
    require(std::isfinite(a), "nonfinite product");
    return a;
}
inline void axpy(Vec& z, const Vec& x, double a) {
    require(x.size()==z.size(), "addition width");
    for (size_t i=0; i<x.size(); ++i) z[i]+=a*x[i];
}
inline Vec encode(const Mat& u, const Vec& x) {
    Vec z;
    for (const auto& row:u) z.push_back(dot(row,x));
    return z;
}
inline Vec decode(const Mat& u, const Vec& z, size_t d) {
    require(u.size()==z.size(), "basis size");
    Vec x(d);
    for (size_t i=0;i<u.size();++i) axpy(x,u[i],z[i]);
    return x;
}
inline void deflate(Vec& x, const Mat& basis) {
    for (const auto& v:basis) axpy(x,v,-dot(v,x));
}

// Symmetric Jacobi rotations on X^T X. Basis vectors are rows, ordered by energy.
inline Mat principal(Mat x, size_t rank, const Mat& locked={}, bool pad=false) {
    require(rank && !x.empty() && !x.front().empty(), "invalid rank or input");
    const size_t d=x.front().size();
    Mat a(d,Vec(d)), rows=a;
    double scale=0;
    for (auto& v:x) {
        valid(v,d);
        scale+=dot(v,v);
        deflate(v,locked);
        for (size_t j=0;j<d;++j) axpy(a[j],v,v[j]);
    }
    require(std::isfinite(scale),"energy overflow");
    for (size_t i=0;i<d;++i) rows[i][i]=1;
    const double tol=scale*std::numeric_limits<double>::epsilon()*8;
    for (size_t sweep=0;;++sweep) {
        bool done=true;
        for (size_t i=0;i<d;++i) for (size_t j=i+1;j<d;++j) {
            const double b=a[i][j];
            if (std::abs(b)<=tol) continue;
            done=false;
            const double t=(a[j][j]-a[i][i])/(2*b);
            const double r=std::copysign(1.0,t)/(std::abs(t)+std::hypot(1.0,t));
            const double c=1/std::sqrt(1+r*r), s=c*r;
            a[i][i]-=r*b;
            a[j][j]+=r*b;
            a[i][j]=a[j][i]=0;
            for (size_t k=0;k<d;++k) {
                if (k!=i && k!=j) {
                    const double p=a[i][k], q=a[j][k];
                    a[k][i]=a[i][k]=c*p-s*q;
                    a[k][j]=a[j][k]=s*p+c*q;
                }
                const double p=rows[i][k], q=rows[j][k];
                rows[i][k]=c*p-s*q;
                rows[j][k]=s*p+c*q;
            }
        }
        if (done) break;
        if (sweep>=100) throw std::runtime_error("Jacobi did not converge");
    }
    std::vector<size_t> order(d);
    std::iota(order.begin(),order.end(),0);
    std::stable_sort(order.begin(),order.end(),[&](size_t i,size_t j){
        return a[i][i]>a[j][j];
    });
    Mat result;
    for (auto i:order) {
        if (result.size()==rank || (!pad && a[i][i]<=tol*d)) break;
        Vec v=rows[i];
        deflate(v,locked);
        deflate(v,result);
        const double n=std::sqrt(dot(v,v));
        if (n<1e-10) continue;
        for (auto& e:v) e/=n;
        result.push_back(std::move(v));
    }
    require(!pad || result.size()==rank,"missing cache axis");
    return result;
}

class CartridgeExtractor {
    size_t width=0;
    std::vector<int> owner;
    Tensor spaces;

    Vec group(const Vec& g, const Mat& x, int id) const {
        valid(g,owner.size());
        require(x.size()==owner.size(),"unit count");
        Vec z(width);
        for (size_t u=0;u<owner.size();++u) {
            valid(x[u],width);
            require(g[u]>=0 && (!g[u] || owner[u]>=0),"bad or unseen route");
            if (owner[u]==id) axpy(z,x[u],g[u]);
        }
        return z;
    }
public:
    const auto& assignment() const {return owner;}
    const auto& bases() const {return spaces;}
    CartridgeExtractor(const std::vector<int>& tasks, const Mat& g, const Tensor& x,
                       const std::vector<size_t>& ranks) {
        require(!g.empty() && g.size()==tasks.size() && x.size()==g.size() &&
                !x[0].empty() && ranks.size()>=3, "trace dimensions");
        width=x[0][0].size();
        owner.assign(g[0].size(),-1);
        std::vector<bool> seen(ranks.size());
        seen[0]=true;
        for (size_t i=0;i<g.size();++i) {
            const int t=tasks[i];
            require(t>0 && size_t(t)<ranks.size(),"task index");
            seen[t]=true;
            valid(g[i],owner.size());
            for (size_t j=0;j<owner.size();++j) if (g[i][j]>0) {
                int& a=owner[j];
                if (a<0) a=t;
                else if (a!=t) a=0;
            }
        }
        Mat locked;
        for (size_t j=0;j<ranks.size();++j) {
            require(seen[j],"missing task");
            Mat z;
            for (size_t i=0;i<g.size();++i) z.push_back(group(g[i],x[i],int(j)));
            auto u=principal(z,ranks[j],locked);
            locked.insert(locked.end(),u.begin(),u.end());
            spaces.push_back(std::move(u));
        }
    }
    Vec compose(const Vec& g, const Mat& x, const std::vector<int>& domains,
                bool project=true) const {
        std::vector<bool> active(spaces.size());
        active[0]=true;
        for (int t:domains) {
            require(t>0 && size_t(t)<active.size() && !active[t],"bad domain");
            active[t]=true;
        }
        Vec out(width);
        for (size_t i=0;i<active.size();++i) if (active[i]) {
            auto y=group(g,x,int(i));
            if (project) y=decode(spaces[i],encode(spaces[i],y),width);
            axpy(out,y,1);
        }
        valid(out,width);
        return out;
    }
};

// Conservative interval arithmetic for binary64 boxes. Compile without fast-math.
inline double up(double x) {
    return std::nextafter(x,std::numeric_limits<double>::infinity());
}
inline double down(double x) {return -up(-x);}
struct Range {double lo,hi;};
inline Range bound(const Vec& x, const Vec& y) {
    require(x.size()==y.size(),"interval width");
    Range z{0,0};
    for (size_t i=0;i<x.size();++i) {
        const double p=x[i]*y[i];
        z={down(z.lo+down(p)),up(z.hi+up(p))};
        require(std::isfinite(z.lo) && std::isfinite(z.hi),"interval overflow");
    }
    return z;
}
struct Read {Vec out,prob; double cap; size_t skipped;};

class HKVCompressor {
    struct Archive {
        Mat keys, values, uk, uv, lo, hi;
    };
    size_t span, hot, rank, block, d, h;
    std::vector<Archive> groups;
    Tensor suffixK,suffixV;

    double dropCost(const Archive& a, const std::vector<Range>& q, size_t i,
                    double best) const {
        double ub=0;
        for (size_t j=0;j<rank;++j) {
            const double l=a.lo[i/block][j], u=a.hi[i/block][j];
            const auto b=q[j];
            const double term=std::max({l*b.lo,l*b.hi,u*b.lo,u*b.hi});
            require(std::isfinite(term),"box overflow");
            ub=up(ub+up(term));
        }
        if (!(ub<best)) return 1;
        const double gap=down(down(best-ub)/up(std::sqrt(double(d))));
        if (!std::isfinite(gap) || gap<=0) return 1;
        double denom=down(1+down(gap/64));
        for (int k=0;k<6;++k) denom=down(denom*denom);
        return up(double(std::min(block,h-i))/denom);
    }

public:
    HKVCompressor(const Tensor& keys, const Tensor& values, size_t s, size_t c,
                  size_t r, size_t b=32):span(s),hot(c),rank(r),block(b) {
        require(span && hot && block && rank && !keys.empty() &&
                keys[0].size()>hot && keys.size()==values.size(),"invalid layout");
        d=keys[0][0].size();
        h=keys[0].size()-hot;
        require(rank<=d && (rank==d || rank<=h),"invalid rank");
        for (size_t l=0;l<keys.size();++l) {
            require(keys[l].size()==h+hot && values[l].size()==h+hot,"cache length");
            for (size_t i=0;i<h+hot;++i) {
                valid(keys[l][i],d);
                valid(values[l][i],d);
            }
            suffixK.emplace_back(keys[l].begin()+h,keys[l].end());
            suffixV.emplace_back(values[l].begin()+h,values[l].end());
            if ((l+1)%span && l+1!=keys.size()) continue;
            Archive a;
            if (rank<d) {
                a.uk=principal(Mat(keys[l].begin(),keys[l].begin()+h),rank,{},true);
                a.uv=principal(Mat(values[l].begin(),values[l].begin()+h),rank,{},true);
            }
            for (size_t i=0;i<h;++i) {
                a.keys.push_back(rank==d ? keys[l][i] : encode(a.uk,keys[l][i]));
                a.values.push_back(rank==d ? values[l][i] : encode(a.uv,values[l][i]));
                if (i%block==0) {
                    a.lo.push_back(a.keys.back());
                    a.hi.push_back(a.keys.back());
                } else for (size_t j=0;j<rank;++j) {
                    a.lo.back()[j]=std::min(a.lo.back()[j],a.keys.back()[j]);
                    a.hi.back()[j]=std::max(a.hi.back()[j],a.keys.back()[j]);
                }
            }
            groups.push_back(std::move(a));
        }
    }
    size_t bytes() const {
        size_t n=2*hot*d*suffixK.size();
        for (const auto& a:groups)
            n+=2*(a.keys.size()*rank + a.uk.size()*d + a.lo.size()*rank);
        return n*sizeof(double);
    }
    Read read(size_t l, const Vec& q, double budget=0, const Mat& current={}) const {
        if (!current.empty()) {
            require(current.size()==2 && budget==0,"current KV override");
            valid(current[0],d);
            valid(current[1],d);
        }
        require(l<suffixK.size() && budget>=0 && budget<1,"invalid read");
        valid(q,d);
        const auto& a=groups[l/span];
        const Vec z=rank==d ? q : encode(a.uk,q);
        const double scale=std::sqrt(double(d));
        double best=-std::numeric_limits<double>::infinity();
        Vec p(h+hot,best);
        std::vector<Range> intervals;
        if (budget>0) {
            if (rank<d) for (const auto& u:a.uk) intervals.push_back(bound(u,q));
            else for (auto x:q) intervals.push_back({x,x});
        }
        for (size_t i=0;i<hot;++i) {
            const auto& key=(!current.empty() && i+1==hot) ? current[0] : suffixK[l][i];
            p[h+i]=dot(q,key)/scale;
            if (budget>0) best=std::max(best,bound(q,suffixK[l][i]).lo);
        }
        double cap=0;
        size_t skipped=0;
        for (size_t i=0;i<h;) {
            const size_t end=i+std::min(block,h-i);
            if (budget>0) {
                const double next=up(cap+dropCost(a,intervals,i,best));
                if (next<=budget) {
                    cap=next;
                    skipped+=end-i;
                    i=end;
                    continue;
                }
            }
            for (;i<end;++i) p[i]=dot(z,a.keys[i])/scale;
        }
        const double m=*std::max_element(p.begin(),p.end());
        double sum=0;
        for (auto& e:p) {e=std::exp(e-m); sum+=e;}
        for (auto& e:p) e/=sum;
        Vec out(rank);
        for (size_t i=0;i<h;++i) if (p[i]) axpy(out,a.values[i],p[i]);
        if (rank!=d) out=decode(a.uv,out,d);
        for (size_t i=0;i<hot;++i) {
            const auto& value=(!current.empty() && i+1==hot) ? current[1] : suffixV[l][i];
            axpy(out,value,p[h+i]);
        }
        valid(out,d);
        return {out,p,cap,skipped};
    }
};

class CoherenceRouter {
public:
    using Signal=std::vector<int16_t>;
    enum Action {keep,swap,loop,verify};
    static Action decide(const Signal& x, const Signal& y) {
        require(!x.empty() && x.size()==y.size() && x.size()<=(1u<<20),"trace length");
        int64_t n=0,d=0;
        for (size_t i=0;i<x.size();++i) {
            const int64_t a=x[i],b=y[i];
            n+=(a-b)*(a-b);
            d+=2*(a*a+b*b);
        }
        if (4*n>=3*d) return verify;
        if (3*n>=d) return loop;
        if (8*n>=d) return swap;
        return keep;
    }
    template<class Run, class Check>
    static auto dispatch(const Signal& x, const Signal& y, Run run, Check check) {
        Action a=decide(x,y);
        auto value=run(a);
        if (check(value)) return std::make_pair(a,std::move(value));
        if (a==verify) throw std::runtime_error("verification failed");
        auto fallback=run(verify);
        if (!check(fallback)) throw std::runtime_error("verification failed");
        return std::make_pair(verify,std::move(fallback));
    }
};
} // namespace local43

