#ifndef EQUIQUANT_HPP
#define EQUIQUANT_HPP

#include <gmpxx.h>

#include <algorithm>
#include <cstddef>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace equiquant {
using Rational = mpq_class;
using Vector = std::vector<Rational>;
using Matrix = std::vector<Vector>;
using Codes = std::vector<std::vector<unsigned>>;

inline Rational ratio(long numerator, long denominator) {
    if (denominator == 0) throw std::invalid_argument("zero denominator");
    return Rational(numerator) / denominator;
}

inline void check(const Matrix& matrix, std::size_t columns) {
    if (matrix.empty() || columns == 0) throw std::invalid_argument("empty input");
    for (const auto& row : matrix)
        if (row.size() != columns) throw std::invalid_argument("invalid shape");
}

struct Quantized {
    unsigned bits;
    Codes codes;
    Vector levels;
    Rational scale;

    Matrix decode() const {
        if (bits < 2 || bits > 16 || levels.size() != (1u << bits) ||
            scale <= 0 || codes.empty())
            throw std::invalid_argument("invalid table");
        for (const auto& x : levels)
            if (abs(x) > 1) throw std::invalid_argument("unnormalised levels");
        Matrix decoded;
        for (const auto& row : codes) {
            Vector weights;
            for (unsigned code : row) weights.push_back(levels.at(code)*scale);
            decoded.push_back(std::move(weights));
        }
        check(decoded, decoded.front().size());
        return decoded;
    }
};

namespace detail {
struct LogSeries {
    Rational sum = 0, term, square;
    unsigned k = 1;
    explicit LogSeries(const Rational& z) : term(2*z), square(z*z) {}

    void advance() {
        sum += term/k;
        term *= square;
        k += 2;
    }

    Rational upper() const { return sum + term/(k*(1-square)); }
};

inline bool upper_wins(const Rational& x, const Rational& lo, const Rational& hi) {
    Rational reduced = hi/lo;
    unsigned power = 0;
    while (reduced >= 2) {
        reduced /= 2;
        ++power;
    }
    const Rational boundary = (hi-lo)/x;
    LogSeries a(ratio(1, 3)), b((reduced-1)/(reduced+1));
    for (;;) {
        a.advance();
        b.advance();
        if (power*a.sum+b.sum > boundary) return true;
        if (power*a.upper()+b.upper() < boundary) return false;
    }
}

inline std::size_t assign(const Rational& x, const Vector& centres) {
    const auto it = std::lower_bound(centres.begin(), centres.end(), x);
    if (it == centres.end()) return centres.size()-1;
    const auto index = static_cast<std::size_t>(it-centres.begin());
    if (!index || *it == x || upper_wins(x, *(it-1), *it)) return index;
    return index-1;
}

using Mass = std::map<Rational, Rational>;
using Labels = std::map<Rational, unsigned>;
inline std::pair<Vector, Labels> flow(const Mass& mass, unsigned n) {
    Vector centres;
    if (n >= mass.size()) {
        Labels labels;
        for (const auto& entry : mass) {
            labels[entry.first] = static_cast<unsigned>(centres.size());
            centres.push_back(entry.first);
        }
        return {centres, labels};
    }
    const Rational scale = mass.rbegin()->first;
    for (unsigned j = 1; j <= n; ++j) centres.push_back(scale*j/n);
    Rational top = 0, bottom = 0;
    for (const auto& [x, factor] : mass) {
        top += factor*x;
        bottom += factor*centres[assign(x, centres)];
    }
    for (auto& c : centres) c *= top/bottom;
    for (;;) {
        Vector totals(centres.size()), counts(centres.size()), means;
        Labels labels;
        for (const auto& [x, factor] : mass) {
            const std::size_t j = assign(x, centres);
            labels[x] = static_cast<unsigned>(j);
            totals[j] += factor*x;
            counts[j] += factor;
        }
        for (std::size_t j = 0; j < centres.size(); ++j)
            if (counts[j] != 0) means.push_back(totals[j]/counts[j]);
        if (means.size() < n) {
            std::vector<std::pair<Rational, Rational>> seeds;
            for (const auto& [x, factor] : mass) {
                Rational residual = abs(x-means.front());
                for (const auto& y : means)
                    if (abs(x-y) < residual) residual = abs(x-y);
                seeds.emplace_back(-factor*residual*residual/x, x);
            }
            std::sort(seeds.begin(), seeds.end());
            for (std::size_t j = 0; means.size() < n; ++j)
                means.push_back(seeds[j].second);
            std::sort(means.begin(), means.end());
            centres = std::move(means);
            continue;
        }
        if (centres == means) return {means, labels};
        centres = std::move(means);
    }
}

inline bool psd(Matrix a, bool strict = false) {
    for (std::size_t i = 0; i < a.size(); ++i) {
        const Rational pivot = a[i][i];
        if (pivot < 0 || (strict && pivot == 0)) return false;
        for (std::size_t j = i+1; j < a.size(); ++j) {
            if (a[i][j] == 0) continue;
            if (pivot == 0) return false;
            const Rational factor = a[i][j]/pivot;
            for (std::size_t k = j; k < a.size(); ++k) a[j][k] -= factor*a[i][k];
        }
    }
    return true;
}

inline Matrix inverse_spd(Matrix a) {
    const auto n = a.size();
    Matrix inverse(n, Vector(n));
    for (std::size_t i = 0; i < n; ++i) inverse[i][i] = 1;
    for (std::size_t i = 0; i < n; ++i) {
        const Rational pivot = a[i][i];
        for (std::size_t j = 0; j < n; ++j) {
            a[i][j] /= pivot;
            inverse[i][j] /= pivot;
        }
        for (std::size_t j = 0; j < n; ++j) {
            if (i == j) continue;
            const Rational factor = a[j][i];
            for (std::size_t k = 0; k < n; ++k) {
                a[j][k] -= factor*a[i][k];
                inverse[j][k] -= factor*inverse[i][k];
            }
        }
    }
    return inverse;
}

inline Rational dot(const Vector& a, const Vector& b) {
    Rational value = 0;
    for (std::size_t k = 0; k < a.size(); ++k) value += a[k]*b[k];
    return value;
}

inline Rational quadratic(const Matrix& a, const Vector& x) {
    Rational value = 0;
    for (std::size_t k = 0; k < a.size(); ++k) value += x[k]*dot(a[k], x);
    return value;
}
}  // namespace detail

inline Quantized quantize(const Matrix& w, unsigned bits, const Matrix& calibration = {}) {
    if (bits < 2 || bits > 16 || w.empty()) throw std::invalid_argument("budget or shape");
    const auto d = w.front().size();
    check(w, d);
    if (!calibration.empty()) check(calibration, d);
    Vector importance(d, 1);
    for (const auto& x : calibration)
        for (std::size_t k = 0; k < d; ++k) importance[k] += x[k]*x[k];
    detail::Mass mass;
    for (const auto& row : w)
        for (std::size_t k = 0; k < d; ++k) mass[abs(row[k])] += importance[k];
    const unsigned reserve = static_cast<unsigned>(mass.erase(0));
    const unsigned n = 1u << (bits-1);
    auto [centres, labels] = mass.empty() ?
        std::make_pair(Vector{}, detail::Labels{}) : detail::flow(mass, n-reserve);
    const Rational scale = centres.empty() ? Rational(1) : centres.back();
    const unsigned pad = n-static_cast<unsigned>(centres.size());
    Vector levels(2*n);
    for (std::size_t j = 0; j < centres.size(); ++j) {
        levels[n+pad+j] = centres[j]/scale;
        levels[n-1-pad-j] = -levels[n+pad+j];
    }
    Codes codes;
    for (const auto& row : w) {
        std::vector<unsigned> encoded;
        for (const auto& x : row) {
            if (x == 0) {
                encoded.push_back(n);
            } else {
                const unsigned k = pad + labels.at(abs(x));
                encoded.push_back(x > 0 ? n+k : n-1-k);
            }
        }
        codes.push_back(std::move(encoded));
    }
    return {bits, codes, levels, scale};
}

struct Certificate {
    bool accepted;
    std::string reason;
    std::size_t sample = 0, winner = 0, rival = 0;
    Rational lhs = 0, rhs = 0;
};

inline Certificate anti_flip(const Matrix& w, const Matrix& candidate, const Matrix& inputs,
                             const Matrix& h, const Matrix& delta, const Rational& rho) {
    if (w.size() < 2 || candidate.size() != w.size() || rho < 0 || rho >= 1)
        throw std::invalid_argument("class count or spectral bound");
    const auto d = w.front().size();
    check(w, d);
    check(candidate, d);
    check(inputs, d);
    check(h, d);
    check(delta, d);
    if (h.size() != d || delta.size() != d) throw std::invalid_argument("metric shape");
    Matrix plus = h, minus = h, shifted = h;
    for (std::size_t i = 0; i < d; ++i) {
        for (std::size_t j = 0; j < d; ++j) {
            if (h[i][j] != h[j][i] || delta[i][j] != delta[j][i])
                throw std::invalid_argument("asymmetric matrix");
            plus[i][j] = rho*h[i][j]+delta[i][j];
            minus[i][j] = rho*h[i][j]-delta[i][j];
            shifted[i][j] += delta[i][j];
        }
    }
    if (!detail::psd(h, true)) return {false, "metric"};
    if (!detail::psd(plus) || !detail::psd(minus)) return {false, "spectrum"};
    const auto inv = detail::inverse_spd(h);
    for (std::size_t i = 0; i < inputs.size(); ++i) {
        const auto& x = inputs[i];
        Vector scores;
        for (const auto& row : w) scores.push_back(detail::dot(x, row));
        const auto it = std::max_element(scores.begin(), scores.end());
        const std::size_t top = static_cast<std::size_t>(it-scores.begin());
        const Rational dual = detail::quadratic(inv, x);
        for (std::size_t j = 0; j < w.size(); ++j) {
            if (top == j) continue;
            Vector e(d);
            for (std::size_t k = 0; k < d; ++k)
                e[k] = candidate[top][k]-w[top][k]-candidate[j][k]+w[j][k];
            const Rational gap = scores[top]-scores[j];
            const Rational lhs = dual*detail::quadratic(shifted, e);
            const Rational rhs = (1-rho)*gap*gap;
            if (lhs >= rhs) return {false, "margin", i, top, j, lhs, rhs};
        }
    }
    return {true, "certified"};
}

inline Certificate anti_flip(const Matrix& w, const Quantized& q, const Matrix& inputs,
                             const Matrix& h, const Matrix& delta, const Rational& rho) {
    return anti_flip(w, q.decode(), inputs, h, delta, rho);
}

inline std::map<unsigned, std::optional<Quantized>> guarded_ladder(
        const Matrix& w, const Matrix& inputs, const Matrix& h, const Matrix& delta,
        const Rational& rho, std::vector<unsigned> budgets = {2, 3, 4, 5},
        const Matrix& calibration = {}) {
    std::map<unsigned, std::optional<Quantized>> result;
    std::sort(budgets.begin(), budgets.end());
    std::optional<Quantized> previous;
    for (unsigned bits : budgets) {
        auto q = quantize(w, bits, calibration);
        if (anti_flip(w, q, inputs, h, delta, rho).accepted) previous = std::move(q);
        result.emplace(bits, previous);
    }
    return result;
}
}  // namespace equiquant
#endif
