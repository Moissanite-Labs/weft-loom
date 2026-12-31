// Deterministic scalar CPU experiments. The exact certificates live in Python.
#include <algorithm>
#include <array>
#include <cmath>
#include <complex>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>
using namespace std;
using Z=complex<double>;
using F=array<double,5>;
using Mat=array<array<Z,2>,2>;
using Word=array<int,5>;
using RNG=mt19937_64;
struct Token { Z k[2], v[2]; };
struct Pos {
    Z rotation;
    double prior,atten,boost,sech,mass;
};
constexpr int arms=6;
constexpr double scale=0.7071067811865475244, delta=0.004, eta=0.55;
constexpr const char* tasks[]={"order","S5","GF2","latest","marker","xor"};
constexpr const char* names[]={"A","B","C","D","E","B0"};

void check(bool ok, const char* s){ if(!ok) throw runtime_error(s); }
template<class T> void permute(T& a,RNG& rng){
    for(int j=int(a.size())-1;j>0;j--) swap(a[j],a[rng()%(j+1)]);
}
double signbit_rng(RNG& rng){return (rng()&1)?1.:-1.;}
double dot(Z a,Z b){return real(conj(a)*b);}
vector<Pos> position(int n){
    vector<Pos> pos;
    for(int i=0;i<n;i++){
        double z=exp(-min(8.,eta*i));
        pos.push_back({polar(1.,-0.21*i),exp(-delta*i),exp(-0.04*i),
                      (1-z*z)/(1+z*z),2*z/(1+z*z),(1+z*z)/2});
    }
    return pos;
}
// Accumulate the two W-weighted tensors before applying both whitening factors.
struct Coupled {
    Mat sum{},mom[2]{};
    void add(const Token& t,double p,double q,double s12,double s21,double prior){
        double a=(p+q)/2, b=(p-q)/2;
        Z c((s12+s21)/2, -(s12-s21)/2);
        double r=sqrt(b*b+norm(c)), h=r>3?3+tanh(r-3):r;
        double fac=prior*exp(a), u=fac*cosh(h), g=r==0?fac:fac*sinh(h)/r;
        Mat w{{{u+g*b,g*c},{g*conj(c),u-g*b}}};
        for(int i=0;i<2;i++) for(int j=0;j<2;j++){
            sum[i][j]+=w[i][j];
            for(int k=0;k<2;k++) mom[k][i][j]+=w[i][j]*t.v[k];
        }
    }
    F finish(){
        double a=sum[0][0].real(), b=sum[1][1].real(), d=a*b-norm(sum[0][1]);
        check(d>0,"nonpositive determinant");
        double g=sqrt(d), f=1/(g*sqrt(a+b+2*g));
        Mat s{{{(b+g)*f,-sum[0][1]*f},{-sum[1][0]*f,(a+g)*f}}};
        Z out[2]{};
        for(int i=0;i<2;i++) for(int j=0;j<2;j++) for(int k=0;k<2;k++) for(int l=0;l<2;l++)
            out[i]+=s[i][j]*mom[l][j][k]*s[k][l];
        return {real(out[0]),imag(out[0]),real(out[1]),imag(out[1]),1};
    }
};
using Views=array<F,arms>;
Views readout(const vector<Token>& seq,const vector<Pos>& pos,int task){
    Z query[2]={1.,Z(0,1)};
    if(task==4) query[0]=query[1]=0;
    Z num[arms][2]{};
    double den[arms][2]{};
    Coupled head;
    for(size_t d=0;d<seq.size();d++){
        const Token& t=seq[d]; const Pos& p=pos[d];
        Z rk[2]={p.rotation*t.k[0],p.rotation*t.k[1]};
        double raw[2]={scale*dot(query[0],rk[0]),scale*dot(query[1],rk[1])};
        head.add(t,raw[0],raw[1],scale*dot(query[0],rk[1]),scale*dot(query[1],rk[0]),p.prior);
        for(int i=0;i<2;i++){
            Z k=t.k[i], boosted=k;
            double mass=1;
            if(d>0){
                double n=sqrt(norm(k)+1e-12), u=clamp(real(k)/n,-.999999,.999999);
                double g=1+u*p.boost;
                boosted=Z(n*(u+p.boost)/g,p.sech*imag(k)/g);
                mass=g*p.mass;
            }
            double a=exp(raw[i]), b=exp(raw[i]*p.atten);
            double w[arms]={a*p.prior,b*p.prior,mass*p.prior*exp(scale*dot(query[i],boosted)),
                            0,b*p.prior*mass,b};
            for(int j=0;j<arms;j++) if(j!=3){
                num[j][i]+=w[j]*t.v[i];
                den[j][i]+=w[j];
            }
        }
    }
    Views results{};
    for(int j=0;j<arms;j++){
        if(j==3){results[j]=head.finish();continue;}
        Z u=num[j][0]/den[j][0], v=num[j][1]/den[j][1];
        results[j]={real(u),imag(u),real(v),imag(v),1};
    }
    for(auto f:results) for(double x:f) check(isfinite(x),"feature");
    return results;
}
Token symbol(double s){
    return {{Z(s,.3),Z(.4,s)},{Z(s,.5*s),Z(-s,.3*s)}};
}
vector<Token> sample(int task,int n,int label,RNG& gen){
    vector<Token> a(n); // increasing lag, so index n-1 is earliest
    double target=label?1.:-1.;
    if(task==0){
        int j=gen()%n, k=gen()%(n-1);
        if(k>=j) k++;
        if(j>k) swap(j,k);
        // A=(01), B=(12), signed by +,-. AB sends 0 to 2 and BA sends 0 to 1.
        a[k]=symbol(target); a[j]=symbol(-target);
    }else if(task==1){
        int state=0;
        for(int j=n-1;j>=0;j--){
            Word pi={0,1,2,3,4}; permute(pi,gen);
            if(j==0) swap(pi[state],*find(pi.begin(),pi.end(),label));
            state=pi[state];
            auto x=[&](int k){return (pi[k]-2)*.5;};
            a[j]={{Z(x(0),x(1)),Z(x(2),x(3))},{Z(x(1),x(3)),Z(x(4),x(0))}};
        }
        check(state==label,"S5 reference");
    }else if(task==2){
        int parity=0;
        for(int j=1;j<n;j++){
            int bit=gen()&1; parity^=bit; a[j]=symbol(bit?1.:-1.);
        }
        a[0]=symbol((parity^label)?1.:-1.);
    }else if(task==3 || task==4){
        int mark=task==3?0:gen()%n;
        for(int j=0;j<n;j++){
            double s=j==mark?target:signbit_rng(gen);
            double key=task==3?2.:(j==mark?1.:-1.);
            a[j]={{Z(key),Z(key)},{Z(s),Z(s)}};
        }
    }else{
        double x=signbit_rng(gen),y=label?-x:x;
        double h=atanh(8./9)/scale;
        a[0]={{Z(0,h*x),Z(h*x)},{Z(),Z(x)}};
        a[1]={{Z(h*y),Z(0,-h*y)},{Z(),Z(y)}};
    }
    return a;
}
struct Model {
    double a[5][10]{};
    void observe(const F& f,int label){
        for(int i=0;i<5;i++){
            for(int j=0;j<5;j++) a[i][j]+=f[i]*f[j];
            a[i][label+5]+=f[i];
        }
    }
    void fit(){
        for(int j=0;j<4;j++) a[j][j]+=.001;
        for(int j=0;j<5;j++){
            int k=j;for(int i=j+1;i<5;i++) if(abs(a[i][j])>abs(a[k][j])) k=i;
            swap(a[j],a[k]);double pivot=a[j][j];check(abs(pivot)>1e-15,"ridge pivot");
            for(double& v:a[j]) v/=pivot;
            for(int i=0;i<5;i++) if(i!=j){
                double t=a[i][j];
                for(int l=0;l<10;l++) a[i][l]-=t*a[j][l];
            }
        }
    }
    int predict(const F& f,int nc){
        int best=0;double high=-1e100;
        for(int j=0;j<nc;j++){
            double score=0;
            for(int i=0;i<5;i++) score+=a[i][j+5]*f[i];
            if(score>high+1e-12){best=j;high=score;}
        }
        return best;
    }
};
void benchmarks(){
    const auto p=position(512);
    for(int seed:{81,137,911,2027,4242,9001,9002,9003,9004,9005,9006,9007,9008}){
      bool replication=seed>=9001;
      for(int task=0;task<6;task++){
        if(replication && task!=4)continue;
        const int nc=task==1?5:2;
        Model models[arms]{};
        for(int n:{0,16,64,256,512}){
            if(replication && (n==16 || n==64))continue;
            bool fit=n==0; int len=fit?16:n, batch=fit?800:(replication?1000:400);
            RNG gen(10000000ULL*seed+task*10000+n),control(99991ULL*seed+1000*task+n);
            vector<int> labels(batch);
            for(int j=0;j<batch;j++) labels[j]=j%nc;
            permute(labels,gen);
            auto nulls=labels;permute(nulls,control);
            int score[4][arms]{}, discord[2][arms][2]{};
            for(int j=0;j<batch;j++){
                auto a=sample(task,len,labels[j],gen);
                auto f=readout(a,p,task);
                if(fit){
                    for(int i=0;i<arms;i++) models[i].observe(f[i],labels[j]);
                    continue;
                }
                auto broken=a;
                permute(a,control);
                auto scramble=readout(a,p,task);
                for(int d=0;d<len;d++) for(int k=0;k<2;k++) broken[d].k[k]=a[d].k[k];
                auto key_only=readout(broken,p,task);
                bool ok[arms]{};
                for(int i=0;i<arms;i++){
                    int pred=models[i].predict(f[i],nc);
                    ok[i]=(pred==labels[j]);
                    score[0][i]+=ok[i];
                    score[1][i]+=pred==nulls[j];
                    score[2][i]+=models[i].predict(scramble[i],nc)==labels[j];
                    score[3][i]+=models[i].predict(key_only[i],nc)==labels[j];
                }
                for(int k=0;k<2;k++) for(int i=0;i<arms;i++)
                    if(ok[k]!=ok[i]) discord[k][i][ok[i]]++;
            }
            if(fit){for(auto& m:models)m.fit();continue;}
            for(int i=0;i<arms;i++){
                cout<<"bench "<<seed<<" "<<tasks[task]<<" "<<len<<" "<<names[i];
                for(auto& s:score)cout<<" "<<s[i];
                for(auto& d:discord)cout<<" "<<d[i][1]<<" "<<d[i][0];
                cout<<"\n";
            }
        }
      }
    }
}

template<class T> struct V {
    T x,y,z;
    V operator+(V a)const{return {x+a.x,y+a.y,z+a.z};}
    V operator-(V a)const{return {x-a.x,y-a.y,z-a.z};}
    V operator*(T t)const{return {x*t,y*t,z*t};}
    V operator/(T t)const{return {x/t,y/t,z/t};}
    T dot(V a)const{return x*a.x+y*a.y+z*a.z;}
    T sq()const{return dot(*this);}
    V cross(V a)const{return {y*a.z-z*a.y,z*a.x-x*a.z,x*a.y-y*a.x};}
    T peak()const{return max({abs(x),abs(y),abs(z)});}
    bool valid()const{return isfinite(x)&&isfinite(y)&&isfinite(z);}
    V<double> wide()const{return {double(x),double(y),double(z)};}
};
using Vec=V<float>;
constexpr const char* opnames[]={"cayley","sphere","ball"};
template<class T> V<T> update(int op,V<T> x,V<T> field,bool safe){
    T m=safe?field.peak():T(1);
    if(op!=1)m=max(m,T(1));
    if(m==0)return x;
    V<T> w=field/m;
    if(op==0){
        T t=1/m;
        auto j=w.cross(x);
        return x+(j*t+w.cross(j))*(T(2)/(t*t+w.sq()));
    }
    if(op==1){
        T length=sqrt(w.sq());
        if(length==0)return x;
        T boost=(m>=64)?T(1):tanh(m*length/T(2));
        V<T> p=w*(boost/length);
        T a=1+p.sq()/T(4), z=p.dot(x);
        T d=a*a+p.sq()+T(2)*a*z;
        return (x*(a*a-p.sq())+p*(T(2)*(a+z)))/d;
    }
    // Coordinates scaled by sqrt(c), with c = 1/16.
    T t=1/m;
    V<T> b=w*(T(.25)/sqrt(t*t+(T(25)/T(144))*w.sq()));
    V<T> u=x/(1+(T(3)/T(20))*x.sq());
    T w2=2*u.dot(b);
    return (u*(1+w2+b.sq())+b*(1-u.sq()))/(1+w2+u.sq()*b.sq());
}
Vec stimulus(int mode,int step){
    float s=step%2?-1.f:1.f;
    if(mode==0) return {.1f,.2f,-.3f};
    if(mode==1) return Vec{.1f,.2f,-.3f}*s;
    if(mode==2) return {(step%8==7?-2400.f:2400.f),0,0};
    if(mode==3) return Vec{1e38f,-5e37f,2.5e37f}*s;
    if(mode==6)return {0,0,0};
    return {mode==4?-32.f:-3.25f,0,0};
}
void drift(){
    const char* drives[]={"constant","reverse","pulse","extreme","antipode","repeller","zero"};
    for(int mode=0;mode<7;mode++) for(int op=0;op<3;op++)
    for(int safe=0;safe<2;safe++) for(int period:{0,64}){
        Vec x=op==2?Vec{.875f,0,0}:Vec{1,0,0};
        auto ref=x.wide();
        double defect=0,maxerr=0,peak=0,referr=0;
        int projections=0;
        for(int step=1;step<=100000;step++){
            Vec field=stimulus(mode,step-1);
            ref=update(op,ref,field.wide(),true);
            x=update(op,x,field,bool(safe));
            check(ref.valid(),"invalid reference");
            if(!x.valid() || !isfinite(x.sq())){
                check(!safe || op==1,"safe finite failure");
                cout<<"failed "<<opnames[op]<<" "<<drives[mode]<<" "<<safe<<" "<<period<<" "<<step<<"\n";
                break;
            }
            double r2=x.wide().sq();
            peak=max(peak,r2);
            defect=max(defect,op==2?max(0.,r2-.95805*.95805):abs(r2-1));
            if(period && step%period==0){
                if(op!=2 || x.sq()>.95805f*.95805f){
                    check(x.sq()>0,"zero projection");
                    x=x*((op==2?.95805f:1.f)/sqrt(x.sq()));projections++;
                }
            }
            auto truth=ref;
            if(mode>=4 && op==1){
                truth={1.,0.,0.}; // exact fixed point, even FP64 can switch poles
                referr=max(referr,sqrt((truth-ref).sq()));
            }
            double err=sqrt((x.wide()-truth).sq());
            maxerr=max(maxerr,err);
            if(step==10000 || step==100000)
                cout<<"drift "<<opnames[op]<<" "<<drives[mode]<<" "<<safe<<" "<<period<<" "<<step
                    <<" "<<defect<<" "<<peak<<" "<<err<<" "<<maxerr<<" "<<projections<<" "<<referr<<"\n";
        }
    }
    for(int op=0;op<3;op++) for(float x:{1e10f,1e20f,1e38f})
    for(int axis=0;axis<2;axis++)for(int safe=0;safe<2;safe++){
        Vec field=axis?Vec{x,-x,x}:Vec{x,0,0}, init=op==2?Vec{}:Vec{0,1,0};
        auto y=update(op,init,field,bool(safe));
        auto ref=update(op,init.wide(),field.wide(),true);
        cout<<"extreme "<<opnames[op]<<" "<<int(round(log10(x)))<<" "<<axis<<" "<<safe;
        if(y.valid()){
            double err=sqrt((y.wide()-ref).sq());
            check(!safe || err<2e-6,"extreme discrepancy");
            cout<<" "<<err<<" "<<y.x<<" "<<y.y<<" "<<y.z;
        }else check(!safe,"extreme nonfinite");
        cout<<"\n";
    }
    // Rounded-input secants on the same fixed or feedback drive.
    for(int j=0;j<3;j++){
        Vec x{.95804f,0,0},y{.95704f,0,0};
        if(j==2){x={.001f,0,0};y={0,0,0};}
        auto start=sqrt((x.wide()-y.wide()).sq());
        for(int step=1;step<=2;step++){
            Vec b{-2400.f,0,0};
            if(j==1 && step==2)b=b*(-1);
            x=update(2,x,j==2?x*4:b,true);
            y=update(2,y,j==2?y*4:b,true);
            cout<<"gain "<<j<<" "<<step<<" "<<sqrt((x.wide()-y.wide()).sq())/start<<"\n";
        }
    }
}
void stresses(){
    // Float secants inside the certified domain. Record the largest observed gain.
    for(int op=0;op<3;op++){
        double maximum=0, peak=0;
        int tested=0;
        auto pair_gain=[&](Vec x,Vec y,Vec field){
            auto a=update(op,x,field,true),b=update(op,y,field,true);
            check(a.valid() && b.valid(),"probe finite");
            double gain=sqrt((a.wide()-b.wide()).sq()/(x.wide()-y.wide()).sq());
            maximum=max(maximum,gain);
            peak=max({peak,a.wide().sq(),b.wide().sq()});
            tested++;
        };
        for(int j=0;j<=32;j++) for(int k=0;k<=32;k++){
            double phi=acos(-1.)*j/32;
            float f=k==32?1e38f:float(k)/float(32-k)*4;
            Vec field{float(f*cos(phi)),float(f*sin(phi)),0};
            for(int i=0;i<=64;i++){
                if(op==2){
                    Vec x{.95745f*i/64,0,0};
                    for(Vec h:{Vec{.0005f,0,0},Vec{0,.0005f,0},Vec{.0003f,.0004f,0},Vec{0,0,.0005f}})
                        pair_gain(x+h,x-h,field);
                }else{
                    double a=acos(-1.)*i/64;
                    auto unit=[](double t){return Vec{float(cos(t)),float(sin(t)),0};};
                    pair_gain(unit(a+.0005),unit(a-.0005),field);
                }
            }
        }
        cout<<"stress "<<opnames[op]<<" "<<tested<<" "<<maximum<<" "<<peak<<"\n";
    }
}
int main(){
    static_assert(numeric_limits<float>::is_iec559 && numeric_limits<float>::digits==24);
    cout<<setprecision(12);
    for(double x:{-1.,1.}) for(double y:{-1.,1.}){
        Coupled probe;
        double r=atanh(8./9);
        probe.add({{0.,0.},{0.,x}},0,0,x*r,x*r,1.);
        probe.add({{0.,0.},{0.,y}},y*r,-y*r,0,0,1.);
        check(abs(probe.finish()[0]-(x==y?0.:4./7))<1e-13,"XOR identity");
    }
    benchmarks();
    drift();
    stresses();
}
