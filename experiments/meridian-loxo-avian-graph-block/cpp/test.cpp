#include "graph.hpp"
#include <iostream>

int main() {
    using graph::Rational;
    using graph::GF2;
    using graph::Sparse;
    mpq_class p("121576654590569288010000000000000000000000007/17");
    p.canonicalize();
    Sparse<Rational> r{2,{{0,1,p},{1,1,mpq_class(1,3)},{0,0,-1}}};
    const auto z=r.step({mpq_class(7,11),mpq_class(-2,5)});
    if (z[0]!=mpq_class(-7,11) || 165*z[1]!=105*p-22) return 1;
    Sparse<GF2> g{2,{{0,0,1},{1,0,1},{0,1,1},{1,1,0}}};
    for (int i=0; i<4; ++i) {
        const std::uint8_t a=i&1,b=i>>1;
        const auto y=g.step({a,b});
        if (y[0]!=(a^b) || y[1]!=a) return 1;
    }
    std::cout << "C++ sparse rational and GF2 checks passed\n";
}

