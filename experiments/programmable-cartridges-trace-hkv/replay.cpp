#include "local43.hpp"
#include <iomanip>
#include <iostream>

using namespace local43;
namespace {
template<class T> T take() {
    T a{};
    if (!(std::cin>>a)) throw std::invalid_argument("truncated input");
    return a;
}
size_t dim() {
    const auto n=take<int>();
    require(n>0 && n<=1048576,"dimension");
    return size_t(n);
}
template<class T> std::vector<T> row(size_t n) {
    std::vector<T> a(n);
    for (auto& v:a) v=take<T>();
    return a;
}
Mat matrix(size_t n, size_t d) {
    Mat a;
    for (size_t i=0;i<n;++i) a.push_back(row<double>(d));
    return a;
}
Tensor tensor(size_t l,size_t n,size_t d) {
    Tensor a;
    for (size_t i=0;i<l;++i) a.push_back(matrix(n,d));
    return a;
}
template<class T> void emit(const std::vector<T>& v) {
    for (auto a:v) std::cout<<a<<' ';
    std::cout<<'\n';
}
void extract() {
    const size_t n=dim(), units=dim(), width=dim(), tasks=dim();
    const auto ranks=row<size_t>(tasks+1);
    const auto labels=row<int>(n);
    const auto g=matrix(n,units);
    const auto x=tensor(n,units,width);
    CartridgeExtractor bank(labels,g,x,ranks);
    emit(bank.assignment());
    std::vector<int> all(tasks);
    std::iota(all.begin(),all.end(),1);
    for (size_t i=0;i<n;++i) {
        emit(bank.compose(g[i],x[i],{}));
        emit(bank.compose(g[i],x[i],all));
        emit(bank.compose(g[i],x[i],all,false));
    }
}
void compress(bool fresh) {
    const size_t l=dim(), t=dim(), d=dim(), s=dim(), c=dim(), r=dim(), b=dim();
    const double budget=take<double>();
    const auto k=tensor(l,t,d);
    const auto v=tensor(l,t,d);
    HKVCompressor archive(k,v,s,c,r,b);
    std::cout<<archive.bytes()<<'\n';
    for (size_t i=0;i<l;++i) {
        const Vec q=row<double>(d);
        auto a=archive.read(i,q,budget,fresh ? matrix(2,d) : Mat{});
        emit(a.out);
        emit(a.prob);
        std::cout<<a.cap<<' '<<a.skipped<<'\n';
    }
}
void route() {
    using R=CoherenceRouter;
    const size_t n=dim(), d=dim();
    for (size_t i=0;i<n;++i) {
        auto x=row<int16_t>(d);
        auto y=row<int16_t>(d);
        auto test=R::dispatch(x,y,[](R::Action a){return a==R::verify;},
                              [](bool v){return v;});
        require(test.first==R::verify && test.second,"fallback");
        std::cout<<R::decide(x,y)<<'\n';
    }
}
} // namespace

int main() {
    std::cout<<std::setprecision(17);
    try {
        const auto command=take<std::string>();
        if (command=="archive" || command=="current") compress(command=="current");
        else if (command=="bank") extract();
        else if (command=="route") route();
        else throw std::invalid_argument("expected bank, archive, current or route");
        std::string extra;
        require(!(std::cin>>extra),"trailing data");
    } catch (const std::exception& e) {
        std::cerr<<e.what()<<'\n';
        return 2;
    }
}

