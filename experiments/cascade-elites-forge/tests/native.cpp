#include <cassert>
#include <climits>
#include <random>
#include "../src/cpp/quant.cpp"

int main() {
    int xy[] = {512,-512,0,0,1,-1,2,-2};
    int p[] = {1,3,6,10,16,22,60,512};
    std::int64_t out[28];
    for (int m : {4,8}) {
        assert(ce_loss(xy,8,65,0,p,m,out,28)==0);
        assert(out[4]==6);
        assert(ce_loss(xy,8,63,16,p,m,out,28)==0);
        assert(ce_loss(xy,8,63,16,p,m,out,3*m+3)==-1);
        assert(ce_loss(xy,7,63,16,p,m,out,28)==-1);
        assert(ce_loss(xy,8,INT_MAX,16,p,m,out,28)==-1);
        assert(ce_loss(nullptr,8,63,16,p,m,out,28)==-1);
        assert(ce_repair(p,m,0,1,65*20)==2);
        assert(ce_repair(p,m,m-1,1,65*600)==512);
        assert(ce_repair(p,m,m,1,65)==-1);
        assert(ce_repair(p,m,0,INT64_MAX,0)==-1);
        assert(ce_repair(p,m,0,1,INT64_MAX)==-1);
    }
    // Probe every supported angle with full-scale signed data. A scalar
    // exhaustive search below checks the midpoint walk under both sanitizers.
    std::mt19937 rng(401);
    int inputs[128];
    for (int a=0; a<=65; ++a) for (int b=0; b<=65; ++b) {
        if (a*a+b*b != 65*65) continue;
        for (int m : {4,8}) for (int r=0; r<64; ++r) {
            for (int &x : inputs) x = int(rng()%1025)-512;
            assert(ce_loss(inputs,128,a,b,p,m,out,4+3*m)==0);
            std::int64_t total=0, peak=-1;
            int first=-1;
            for (int i=0; i<128; ++i) {
                int u=inputs[i&~1], v=inputs[i|1];
                auto mag=std::abs(i%2 ? a*v-b*u : a*u+b*v);
                std::int64_t best=INT64_MAX;
                for (int j=0; j<m; ++j) {
                    std::int64_t d=mag-65*p[j];
                    best=std::min(best,d*d);
                }
                total+=best;
                if (best>peak) {peak=best; first=i;}
            }
            assert(total==out[0] && peak==out[1] && first==out[2]);
        }
    }
    xy[2]=INT_MIN;
    assert(ce_loss(xy,8,65,0,p,4,out,28)==-2);
    p[1]=p[0];
    assert(ce_loss(xy,8,65,0,p,4,out,28)==-1);
}
