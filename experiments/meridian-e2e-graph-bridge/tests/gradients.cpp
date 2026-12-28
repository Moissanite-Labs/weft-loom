#include "data.hpp"
#include "learn.hpp"
#include <fstream>
#include <filesystem>
using namespace meridian;
int main(int argc,char** argv) {
    require(argc==2,"probe directory");
    std::filesystem::create_directories(argv[1]);
    for(int t=0;t<4;++t) {
        Machine m(t);
        Corpus data(m,0);
        Weights w(m,0),g=w;
        std::ofstream out(std::string(argv[1])+"/"+names[t]+".txt");
        out<<std::setprecision(17);
        auto emit=[&](const auto& a) {
            for(auto x:a) out<<x<<' ';
            out<<'\n';
        };
        for(int i=0;i<200;++i) { emit(data.xs[i]); emit(data.ys[i]); }
        emit(w.embedding); emit(w.head);
        Adam e(w.embedding.size()),h(w.head.size());
        for(int epoch=1;epoch<=2;++epoch) {
            double loss=objective(m,w,data.xs,data.ys,epoch==1?1.:.87,epoch==1?0.:.06,g);
            out<<loss<<'\n';
            emit(g.embedding); emit(g.head);
            e.step(w.embedding,g.embedding,.014,epoch);
            h.step(w.head,g.head,.004,epoch);
            emit(w.embedding); emit(w.head);
        }
        require(bool(out),"write probe");
    }
}
