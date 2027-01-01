#include "checks.hpp"
#include "soft.hpp"
#include "baselines.hpp"
#include <chrono>
#include <filesystem>
#include <map>
#include <set>
#include <sstream>

using namespace meridian;
namespace fs=std::filesystem;
template<class T> std::string join(const std::vector<T>& xs) {
    std::ostringstream s;
    for(size_t i=0;i<xs.size();++i) s<<(i?" ":"")<<xs[i];
    return s.str();
}
struct Files {
    std::string out;
    std::ofstream train,metrics,accuracy,examples,bench,table;
    explicit Files(const std::string& dir):out(dir),
        train(dir+"/training.csv"),metrics(dir+"/routing.csv"),accuracy(dir+"/accuracy.csv"),
        examples(dir+"/probes.csv"),bench(dir+"/throughput.csv"),table(dir+"/scores.csv") {
        train<<std::setprecision(17)<<"seed,task,method,params,examples,max_length,loss,train_correct,fd_error,initial_bridge_loss\n";
        metrics<<std::setprecision(17)<<"seed,task,method,kurtosis,gate,protected,bytes,params,gap_q40,epsilon_q40,sufficient,wrong,ties,weak_token,rival,token_gold_selected\n";
        accuracy<<"seed,task,method,length,correct,trials\n";
        examples<<"seed,task,symbols,input,answer,stream,scan\n";
        bench<<"task,mode,length,repetitions,ns,tokens_per_s,peak_array_bytes,checksum\n";
        table<<"seed,task,bits,token,symbol,reference,scores_q40\n";
        fs::create_directories(dir+"/models");
    }
    void done() {
        for(auto* f:{&train,&metrics,&accuracy,&examples,&bench,&table}) {
            f->close();
            require(bool(*f),"write results");
        }
    }
};
struct Variants {
    const Machine& m;
    const Corpus& c;
    Files& files;
    int seed;
    std::string prefix;
    Real z;
    double kurt,gamma;
    std::map<std::string,Word> routes;
    Variants(const Machine& model,const Corpus& data,Files& f,int s,const Weights& w)
        :m(model),c(data),files(f),seed(s),prefix(std::to_string(s)+","+names[m.t]+","),
         z(scores(m,w)),kurt(codec::kurtosis(w.embedding)),gamma(Margin(m,z,z,c.truth).gap) {
        // Evaluation labels are used here for reporting only.
        checkpoint(w,{},0,"full","none");
        for(int b:{3,4}) {
            const std::string bit=std::to_string(b);
            Weights q=w;
            q.embedding=rtn(w.embedding,b);
            add("rtn_guard"+bit,q,"none",true);
            q.head=rtn(w.head,b);
            add("rtn"+bit,q,"none",false);
            q.embedding=w.embedding;
            for(double& a:q.embedding) a=clip(a);
            q.embedding=rtn(q.embedding,b);
            add("clipped_rtn"+bit,q,"none",false);
            for(bool vq:{false,true}) {
                auto image=codec::pack(w.embedding,b,vq);
                std::string kind=vq?"vq":"w80";
                q=w;
                q.embedding=codec::unpack(image);
                add(kind+"_guard"+bit,q,kind,true,image.bytes.size()+8+4*m.d);
                q.head=rtn(w.head,b);
                add(kind+"_"+bit,q,kind,false);
                if(vq==(kurt>50.)) {
                    add("gate_local"+bit,q,kind,false);
                    // Matched no-isolation ablation using a shared tensor scale.
                    double mx=0;
                    for(double a:w.embedding) mx=std::max(mx,std::abs(a));
                    q.head=rtn(w.head,b,mx);
                    add("gate_shared"+bit,q,kind,false);
                    checkpoint(w,image,b,"braid"+bit,kind);
                }
            }
        }
    }
    void add(const std::string& name,Weights q,const std::string& gate,bool kept,size_t bytes=0) {
        snap(q);
        Real approx=scores(m,q);
        routes[name]=decode(m,approx);
        Margin stat(m,z,approx,c.truth);
        files.metrics<<prefix<<name<<','<<kurt<<','<<gate<<','<<(kept?m.d:0)<<',';
        if(bytes) files.metrics<<bytes;
        files.metrics<<','<<m.params()<<','<<units(stat.gap)<<','<<units(stat.eps)<<','
            <<(2*stat.eps<gamma)<<','<<stat.wrong<<','<<stat.ties<<','<<stat.token<<','
            <<stat.other<<','<<stat.errors<<'\n';
    }
    void checkpoint(const Weights& w,const codec::Packed& packet,int bits,const std::string& name,
                    const std::string& gate) {
        Bytes buf=encode(m,w,packet);
        if(bits) require(buf.size()*8<=size_t(m.params()*bits),"rate budget");
        std::string path=files.out+"/models/"+names[m.t]+"_"+std::to_string(seed)+"_"+std::to_string(bits)+".mrd";
        write_file(path,buf);
        Weights disk=load(m,read_file(path),bits);
        Real q=scores(m,disk);
        guard(m,z,q);
        add(name,disk,gate,bits!=0,buf.size());
        attack_checks(m,buf,bits,z);
        stress(m,c,routes.at(name));
        for(int u=0;u<m.v;++u) {
            std::vector<int64_t> row;
            for(int i=0;i<m.k;++i) row.push_back(units(q[u*m.k+i]));
            files.table<<prefix<<bits<<','<<u<<','<<c.symbol[u]<<','<<c.truth[u]<<','<<join(row)<<'\n';
        }
    }
};

void benchmark(Files& f,const Machine& m,const Word& route,Corpus& c) {
    const auto path=f.out+"/models/"+names[m.t]+"_0_3.mrd";
    Weights deployed=load(m,read_file(path),3);
    size_t transitions=0;
    for(const auto& map:m.to) transitions+=map.capacity();
    for(int len:{1024,4096,8192}) {
        const Word x=c.random(len);
        const int reps=1048576/len;
        uint64_t expected=0;
        for(int mode=0;mode<3;++mode) {
            std::array<int64_t,5> ns{};
            uint64_t digest=0;
            size_t peak=0;
            for(auto& elapsed:ns) {
                auto t=std::chrono::steady_clock::now();
                for(int j=0;j<reps;++j) {
                    Word y;
                    if(mode==0) y=streaming(m,route,x);
                    if(mode==1) y=batch(m,route,x);
                    if(mode==2) {
                        auto r=decode(m,scores(m,deployed));
                        y=streaming(m,r,x);
                    }
                    for(int u:y) digest=(digest*31)^uint64_t(1+u);
                    size_t shared=sizeof(int)*(route.capacity()+x.capacity()+transitions);
                    size_t execute=sizeof(int)*(y.capacity()+5);
                    if(mode==1) execute+=(extent(x.size())+3)*sizeof(Map);
                    if(mode==2) {
                        shared+=(deployed.embedding.capacity()+deployed.head.capacity())*sizeof(double);
                        execute=std::max(execute,size_t(m.v*m.k)*sizeof(double));
                    }
                    peak=std::max(peak,shared+execute);
                }
                elapsed=std::chrono::duration_cast<std::chrono::nanoseconds>(
                    std::chrono::steady_clock::now()-t).count();
            }
            if(!mode) expected=digest;
            require(digest==expected,"benchmark checksum");
            std::sort(ns.begin(),ns.end());
            f.bench<<names[m.t]<<','<<std::array{"stream","batch","forward"}[mode]<<','<<len
                   <<','<<reps<<','<<ns[2]<<','<<int64_t(1.e9*len*reps/ns[2])<<','<<peak<<','<<digest<<'\n';
        }
    }
}
void run(Files& f,int t,int seed,bool quick) {
    Machine m(t);
    Corpus data(m,seed);
    const Words& xs=data.xs;
    const Words& ys=data.ys;
    const int budget=m.params();
    auto fit=train(m,seed,xs,ys,true),control=train(m,seed,xs,ys,false);
    Variants v(m,data,f,seed,fit.w);
    Soft soft(m,control.w);
    base::Net mlp(t,m.v,budget,false,seed+149), attention(t,m.v,budget,true,seed+149);
    double fd=differences(m,xs,ys,seed);
    double fdm=mlp.check(xs[0],ys[0]),fda=attention.check(xs[0],ys[0]);
    double lm=mlp.train(xs,ys),la=attention.train(xs,ys);
    auto record=[&](std::string method,int params,double loss,double err,auto predict,double initial) {
        int right=0;
        size_t largest=0;
        for(size_t i=0;i<xs.size();++i) {
            right+=predict(xs[i])==ys[i];
            largest=std::max(largest,xs[i].size());
        }
        require(params==budget && err<1e-8 && std::isfinite(loss),"training checks");
        f.train<<v.prefix<<method<<','<<params<<','<<xs.size()<<','<<largest<<','<<loss
               <<','<<right<<','<<err<<',';
        if(initial>0) f.train<<initial;
        f.train<<'\n';
    };
    record("full",budget,fit.loss,fd,[&](auto& x){return streaming(m,v.routes.at("full"),x);},fit.initial);
    record("soft",budget,control.loss,fd,[&](auto& x){return soft.predict(x);},control.initial);
    record("mlp",mlp.size(),lm,fdm,[&](auto& x){return mlp.predict(x);},0.);
    record("attention",attention.size(),la,fda,[&](auto& x){return attention.predict(x);},0.);
    std::set<Word> used(xs.begin(),xs.end());
    for(int len:{16,32,64,128,512,1024,2048,4096,8192}) {
        int trials=len>2048 ? 1 : quick ? 2 : 200;
        std::map<std::string,int> right;
        for(int j=0;j<trials;++j) {
            Word x;
            do {x=data.random(len);} while(!used.insert(x).second);
            Word y=data.answer(x);
            for(auto& kv:v.routes) {
                Word stream=streaming(m,kv.second,x);
                right[kv.first]+=stream==y;
                if(kv.first=="full" || kv.first=="braid3" || kv.first=="braid4") {
                    auto scan=batch(m,kv.second,x);
                    require(stream==scan && stream==y,"held-out mismatch");
                    if(j==0 && kv.first=="braid3")
                        f.examples<<v.prefix<<join(data.symbol)<<','<<join(x)<<','<<join(y)<<','
                                  <<join(stream)<<','<<join(scan)<<'\n';
                }
            }
            right["soft"]+=soft.predict(x)==y;
            right["mlp"]+=mlp.predict(x)==y;
            right["attention"]+=attention.predict(x)==y;
        }
        if(len<=2048) for(auto& kv:right)
            f.accuracy<<v.prefix<<kv.first<<','<<len<<','<<kv.second<<','<<trials<<'\n';
    }
    if(seed==0 && !quick) benchmark(f,m,v.routes.at("braid3"),data);
    std::cerr<<"finished "<<seed<<" "<<names[t]<<" margin "<<v.gamma<<" fd "<<fd<<'\n';
}
int main(int argc,char** argv) try {
    if(argc==5 && std::string(argv[1])=="predict") {
        Bytes bytes=read_file(argv[2]);
        Machine m(bytes.at(3));
        Weights w=load(m,bytes,std::stoi(argv[3]));
        auto route=decode(m,scores(m,w));
        bool scan=std::string(argv[4])=="batch";
        require(scan || std::string(argv[4])=="stream","mode");
        std::string line;
        while(std::getline(std::cin,line)) {
            std::istringstream in(line);
            Word x;
            int tok;
            while((in>>std::ws) && !in.eof()) {
                require(bool(in>>tok),"expected integer tokens");
                x.push_back(m.index(tok));
            }
            std::cout<<join(scan?batch(m,route,x):streaming(m,route,x))<<'\n';
        }
        return 0;
    }
    require(argc==3 && (std::string(argv[1])=="quick" || std::string(argv[1])=="run"),
            "run|quick DIRECTORY or predict FILE BITS batch|stream");
    bool quick=std::string(argv[1])=="quick";
    fs::create_directories(argv[2]);
    Files f(argv[2]);
    for(int seed=0;seed<(quick?1:10);++seed)
        for(int t=0;t<4;++t) run(f,t,seed,quick);
    f.done();
} catch(const std::exception& e) {
    std::cerr<<e.what()<<'\n';
    return 1;
}
