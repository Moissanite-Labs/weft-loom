// Exact residuals for a signed product table after a rational plane rotation.
#include <algorithm>
#include <cstdint>
#include <cstdlib>

namespace {
constexpr int den = 65;
constexpr int limit = 512;
bool valid(const int *levels, int m) {
    if (!levels || (m != 4 && m != 8)) return false;
    for (int j = 0; j < m; ++j)
        if (levels[j] < 1 || levels[j] > limit || (j && levels[j] <= levels[j-1]))
            return false;
    return true;
}
}

// Output = total SSE numerator, worst SSE, coordinate, nearest level index,
//          per-code counts, sums of magnitudes, sums of squared residuals.
// Bounds imply each residual is at most 130*512, n <= 2^20, total < 2^53.
extern "C" int ce_loss(const int *xy, int n, int a, int b, const int *p, int m,
                       std::int64_t *out, int cap) {
    if (!xy || !out || !valid(p,m) || cap < 4+3*m || n <= 0 ||
        n > (1<<20) || n%2 || a<0 || b<0 || a>den || b>den ||
        a*a+b*b != den*den) return -1;
    std::fill_n(out, 4+3*m, 0);
    int mid[7];
    for (int j = 1; j < m; ++j) mid[j-1] = den*(p[j-1]+p[j]);
    for (int i = 0; i < n; i += 2) {
        int x = xy[i], y = xy[i+1];
        if (x < -limit || x > limit || y < -limit || y > limit) return -2;
        const int z[2] = {std::abs(a*x+b*y), std::abs(a*y-b*x)};
        for (int k=0; k<2; ++k) {
            int j=0;
            while (j+1<m && 2*z[k]>mid[j]) ++j;
            std::int64_t d = z[k]-den*p[j];
            const auto e = d*d;
            out[0] += e;
            if (e>out[1]) {out[1]=e; out[2]=i+k; out[3]=j;}
            ++out[4+j];
            out[4+m+j] += z[k];
            out[4+2*m+j] += e;
        }
    }
    return 0;
}

// Lloyd update with integer rounding. Project onto the open interval between
// neighbours. The caller decides which obstruction to repair.
extern "C" int ce_repair(const int *p, int m, int j, std::int64_t count,
                         std::int64_t sum) {
    if (!valid(p,m) || j<0 || j>=m || count<=0 || count>(1<<20) ||
        sum<0 || sum>count*den*2*limit) return -1;
    const int low = j ? p[j-1]+1 : 1, high = j+1<m ? p[j+1]-1 : limit;
    return std::clamp(int((sum+count*den/2)/(count*den)),low,high);
}
