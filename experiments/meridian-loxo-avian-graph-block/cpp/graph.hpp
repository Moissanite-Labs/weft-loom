#pragma once
#include <algorithm>
#include <cstdint>
#include <gmpxx.h>
#include <stdexcept>
#include <vector>

namespace graph {
using Id = std::int32_t;

struct Rational {
    using Value = mpq_class;
    static Value product(const Value& a, const Value& b) { return a*b; }
    static void accumulate(Value& a, const Value& b) { a += b; }
};
struct GF2 {
    using Value = std::uint8_t;
    static Value product(Value a, Value b) {
        if (a>1 || b>1) throw std::invalid_argument("expected bits");
        return a & b;
    }
    static void accumulate(Value& a, Value b) { a ^= b; }
};

template<class Ring>
struct Sparse {
    using T = typename Ring::Value;
    struct Edge { std::size_t from, to; T weight; };
    std::size_t n;
    std::vector<Edge> edges;

    std::vector<T> step(const std::vector<T>& x) const {
        if (x.size()!=n) throw std::invalid_argument("wrong vertex count");
        std::vector<T> out(n);
        for (const auto& e : edges)
            Ring::accumulate(out.at(e.to), Ring::product(e.weight, x.at(e.from)));
        return out;
    }
};

// Buffers are disjoint. Python validates maps and sizes before crossing the ABI.
inline void prefix(std::size_t n, std::size_t d, const Id* u, Id* z) {
    std::copy_n(u, d, z);
    for (std::size_t i=1; i<n; ++i)
        for (std::size_t k=0; k<d; ++k)
            z[i*d+k] = u[i*d+z[(i-1)*d+k]];
}

inline void digits(std::size_t n, const Id* u, Id* y) {
    Id c=0;
    for (std::size_t i=0; i<n; ++i) {
        const Id s=u[2*i]+u[2*i+1]+c;
        y[i]=s%10;
        c=s/10;
    }
    y[n]=c;
}

inline void boundary(std::size_t m, std::size_t n, const Id* e, const Id* bits, Id* b) {
    std::fill_n(b, n, 0);
    for (std::size_t i=0; i<m; ++i) {
        b[e[2*i]] ^= bits[i];
        b[e[2*i+1]] ^= bits[i];
    }
}

inline void jump(std::size_t n, std::uint64_t h, const Id* p, Id* y, Id* a, Id* b) {
    std::copy_n(p, n, a);
    for (std::size_t i=0; i<n; ++i) y[i]=static_cast<Id>(i);
    while (h) {
        if (h&1) for (std::size_t i=0; i<n; ++i) y[i]=a[y[i]];
        h >>= 1;
        if (h) {
            for (std::size_t i=0; i<n; ++i) b[i]=a[a[i]];
            std::swap(a,b);
        }
    }
}
}

