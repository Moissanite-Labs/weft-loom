#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <stdexcept>

namespace clockgate {
using U = std::uint64_t;
using Dbl = unsigned __int128;
using State = std::array<U, 6>;
constexpr U mass = U{1} << 14;
constexpr unsigned depth = 22;
static_assert((mass << (2 * depth)) <= (U{1} << 58));

struct Example {
    State initial, anchor;
    std::array<U, 2> keys;
    void check() const {
        for (auto p : {&initial, &anchor}) {
            for (U v : *p)
                if (v == 0 || v > mass) throw std::invalid_argument("invalid mass");
            for (unsigned k : {0u, 3u})
                if ((*p)[k] + (*p)[k+1] + (*p)[k+2] != mass)
                    throw std::invalid_argument("invalid row sum");
        }
        for (U v : keys)
            if (v != 1 && v != 2) throw std::invalid_argument("invalid key");
    }
};

enum class Method { full, l1, fisher, entropy, delta };
struct Prediction {
    unsigned label, steps;
};

namespace detail {
inline U diff(U a, U b) { return a > b ? a-b : b-a; }

inline State advance(const State& p, const Example& x, U scale) {
    State y{};
    for (unsigned k = 0; k != 2; ++k)
        for (unsigned j = 0; j != 3; ++j)
            y[3*k+j] = scale*x.anchor[3*k+j] + x.keys[k]*p[j] + (3-x.keys[k])*p[j+3];
    return y;
}

inline bool l1(const State& p, const State& old, unsigned w) {
    U runner = std::max(p[(w+1)%3], p[(w+2)%3]);
    U rate = 0;
    for (unsigned k : {0u, 3u}) {
        U total = 0;
        for (unsigned j = 0; j != 3; ++j)
            total += diff(p[k+j], 4*old[k+j]);
        rate = std::max(rate, total);
    }
    return p[w] - runner > 3*rate;
}

// The largest mass M is 2^58. Each Fisher comparison is bounded by
// 81 M^6 < 2^355. Six little-endian limbs suffice for every intermediate.
struct Wide {
    std::array<U, 6> words{};
    explicit Wide(U v) { words[0] = v; }
    Wide operator*(U v) const {
        Wide out(0);
        U carry = 0;
        for (unsigned i = 0; i < words.size(); ++i) {
            Dbl z = Dbl(words[i])*v + carry;
            out.words[i] = U(z);
            carry = U(z >> 64);
        }
        return out;
    }
    Wide operator+(const Wide& rhs) const {
        Wide out(0);
        U carry = 0;
        for (unsigned i = 0; i < words.size(); ++i) {
            Dbl z = Dbl(words[i]) + rhs.words[i] + carry;
            out.words[i] = U(z);
            carry = U(z >> 64);
        }
        return out;
    }
    bool operator>(const Wide& rhs) const {
        for (unsigned i = words.size(); i > 0; --i)
            if (words[i-1] != rhs.words[i-1])
                return words[i-1] > rhs.words[i-1];
        return false;
    }
};

// Outward integer bounds avoid wide arithmetic when the comparison has
// enough slack. Divide every factor by the same power of two. Round the
// left factors down and the right factors up. A failed test falls through
// to the full precision comparison. Both sides are homogeneous of degree 6.
inline bool sufficient(const State& p, const State& old, unsigned k,
                       unsigned w, U m, unsigned shift) {
    auto upper = [shift](U v) { return ((v + (U{1} << shift) - 1) >> shift); };
    U a = upper(p[k]), b = upper(p[k+1]), c = upper(p[k+2]);
    U x = upper(diff(p[k], 4*old[k])), y = upper(diff(p[k+1], 4*old[k+1]));
    U z = upper(diff(p[k+2], 4*old[k+2]));
    Dbl s9 = (Dbl(x*x)*(b*c) + Dbl(y*y)*(a*c) + Dbl(z*z)*(a*b))*9;
    Dbl prod = Dbl((p[k] >> shift)*(p[k+1] >> shift)) *
               ((p[k+2] >> shift)*(m >> shift));
    for (unsigned j = 0; j < 3; ++j) {
        if (j == w) continue;
        U u = upper(p[k+w]), v = upper(p[k+j]), other = upper(p[k+3-w-j]);
        U gap = (p[w]-p[j]) >> shift;
        if (prod*(gap*gap) <= s9*(4*u*v+(u+v)*other)) return false;
    }
    return true;
}

inline bool fisher(const State& p, const State& old, unsigned w, U m, unsigned t) {
    for (unsigned k : {0u, 3u}) {
        // A contrast already too large rules out a Fisher certificate.
        for (unsigned j = 0; j < 3; ++j) {
            if (j == w) continue;
            U change = diff(p[k+w]+4*old[k+j], p[k+j]+4*old[k+w]);
            if (p[w]-p[j] <= 3*change) return false;
        }
    }
    for (unsigned k : {0u, 3u}) {
        // Reduced mass <= 2^20, so 162 times its sixth power fits 128 bits.
        if (sufficient(p, old, k, w, m, t > 3 ? 2*t-6 : 0)) continue;
        U a = p[k], b = p[k+1], c = p[k+2];
        U x = diff(a, 4*old[k]), y = diff(b, 4*old[k+1]), z = diff(c, 4*old[k+2]);
        Wide s9 = (Wide(x)*x*b*c + Wide(y)*y*a*c + Wide(z)*z*a*b)*9;
        Wide prod = Wide(a)*b*c*m;
        for (unsigned j = 0; j < 3; ++j) {
            if (j == w) continue;
            U u = p[k+w], v = p[k+j], gap = p[w]-p[j], d = diff(u, v);
            if (!(prod*gap*gap + s9*d*d > s9*(u+v)*m)) return false;
        }
    }
    return true;
}

inline bool stop(Method method, const State& p, const State& old, U m, unsigned t) {
    unsigned w = unsigned(std::max_element(p.begin(), p.begin()+3) - p.begin());
    switch (method) {
        case Method::l1: return l1(p, old, w);
        case Method::fisher: return fisher(p, old, w, m, t);
        case Method::entropy: {
            double entropy = 0.0;
            for (unsigned i = 0; i != 3; ++i) {
                double v = double(p[i])/double(m);
                entropy -= v*std::log(v);
            }
            return entropy < 0.49;
        }
        case Method::delta:
            for (unsigned i = 0; i != 3; ++i)
                if (Dbl(100)*p[i] > Dbl(404)*old[i] || Dbl(400)*old[i] > Dbl(101)*p[i])
                    return false;
            return true;
        case Method::full: return false;
    }
    throw std::invalid_argument("unknown method");
}
}  // namespace detail

inline Prediction predict(const Example& x, Method method) {
    x.check();
    State p = x.initial;
    for (unsigned t = 1; t <= depth; ++t) {
        State old = p;
        p = detail::advance(old, x, U{1} << (2*t-2));
        if (t == depth || (method != Method::full && detail::stop(method, p, old, mass << (2*t), t)))
            return {unsigned(std::max_element(p.begin(), p.begin()+3) - p.begin()), t};
    }
    throw std::logic_error("unreachable");
}
}  // namespace clockgate
