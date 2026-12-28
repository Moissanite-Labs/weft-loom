#ifndef MERIDIAN_CODEC_HPP
#define MERIDIAN_CODEC_HPP

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <limits>
#include <random>
#include <stdexcept>
#include <vector>

namespace codec {

struct Packed {
    std::vector<unsigned char> bytes;
};

namespace detail {

static_assert(sizeof(double) == 8 && std::numeric_limits<double>::is_iec559,
              "IEEE binary64 is required for the dictionary scale");

inline void require(bool ok) {
    if (!ok) throw std::invalid_argument("invalid weight packet or vector");
}

inline double magnitude(const std::vector<double>& w) {
    require(!w.empty() && w.size() <= UINT32_MAX);
    double s = 0;
    for (double x : w) {
        require(std::isfinite(x));
        s = std::max(s, std::abs(x));
    }
    return s == 0 ? 1 : s;
}

struct Pair {
    double x, y;
};

inline double distance(Pair a, Pair b) {
    const double x = a.x - b.x, y = a.y - b.y;
    return x*x + y*y;
}

inline unsigned nearest(Pair a, const std::vector<Pair>& book) {
    unsigned best = 0;
    double d = distance(a, book[0]);
    for (unsigned k = 1; k < book.size(); ++k) {
        const double next = distance(a, book[k]);
        if (next < d) {
            d = next;
            best = k;
        }
    }
    return best;
}

// Fixed seed k-means++ followed by ten Lloyd updates. Empty cells stay put.
inline std::vector<Pair> fit(const std::vector<Pair>& points, unsigned k) {
    std::mt19937 rng(8128);
    std::vector<Pair> book{points[rng() % points.size()]};
    std::vector<double> d(points.size(), 10.);
    while (book.size() < k) {
        double total = 0;
        for (std::size_t i = 0; i < points.size(); ++i) {
            d[i] = std::min(d[i], distance(points[i], book.back()));
            total += d[i];
        }
        if (total == 0) {
            book.resize(k, points.front());
            break;
        }
        double r = (rng() + 0.5) * (total / 4294967296.);
        std::size_t j = 0;
        while (j + 1 < d.size() && r >= d[j]) r -= d[j++];
        book.push_back(points[j]);
    }
    for (int pass = 0; pass < 10; ++pass) {
        std::vector<Pair> sum(k);
        std::vector<unsigned> count(k);
        for (Pair p : points) {
            const unsigned c = nearest(p, book);
            sum[c].x += p.x;
            sum[c].y += p.y;
            ++count[c];
        }
        for (unsigned c = 0; c < k; ++c)
            if (count[c]) book[c] = {sum[c].x / count[c], sum[c].y / count[c]};
    }
    return book;
}

// Little-endian fields, least significant bit first. FNV-1a detects damage.
inline std::uint32_t checksum(const Packed& packet) {
    std::uint32_t h = 2166136261u;
    for (std::size_t i = 0; i + 4 < packet.bytes.size(); ++i)
        h = (h ^ packet.bytes[i]) * 16777619u;
    return h;
}

struct Writer {
    Packed& packet;
    std::size_t bit = 0;
    void put(std::uint64_t value, unsigned n) {
        for (unsigned i = 0; i < n; ++i, ++bit)
            packet.bytes.at(bit / 8) |= ((value >> i) & 1u) << (bit % 8);
    }
};

struct Reader {
    const Packed& packet;
    std::size_t bit = 0;
    std::uint64_t get(unsigned n) {
        require(bit + n <= packet.bytes.size() * 8);
        std::uint64_t x = 0;
        for (unsigned i = 0; i < n; ++i, ++bit)
            x |= std::uint64_t((packet.bytes.at(bit / 8) >> (bit % 8)) & 1u) << i;
        return x;
    }
};

struct Layout {
    unsigned pairs, width, cells;
    std::size_t bytes;
    Layout(std::size_t n, unsigned bits, unsigned vq) {
        require(n > 0 && (bits == 3 || bits == 4) && vq <= 1);
        pairs = vq ? 1u : n < 10000 ? (bits == 3 ? 6u : 3u) : 6u - bits;
        require(n % (2 * pairs) == 0);
        width = vq ? 2 * bits - (n < 10000 ? 2 : 1) : 7u;
        cells = vq ? (1u << width) : 80u;
        const auto payload = (n / (2 * pairs)) * (width + (vq ? 0 : 3 * pairs));
        bytes = 20 + 4 * cells + (payload + 7) / 8;
    }
};

inline double decode(unsigned word, bool vq) {
    if (!vq) return word / 65535.;
    require(word < 65535);
    return (static_cast<int>(word) - 32767) / 32767.;
}

} // namespace detail

// Population Pearson kurtosis. Use zero for a constant tensor.
inline double kurtosis(const std::vector<double>& w) {
    const double scale = detail::magnitude(w);
    long double mean = 0, m2 = 0, m4 = 0;
    for (double v : w) mean += v / scale;
    mean /= w.size();
    for (double v : w) {
        const long double d = v / scale - mean;
        m2 += d*d;
        m4 += d*d*d*d;
    }
    return m2 == 0 ? 0 : static_cast<double>(w.size() * m4 / (m2*m2));
}

inline Packed pack(const std::vector<double>& w, int bits, bool use_vq) {
    using namespace detail;
    const double scale = magnitude(w);
    const Layout layout(w.size(), bits, use_vq);
    Packed packet{std::vector<unsigned char>(layout.bytes)};
    Writer out{packet};
    out.put(0x314d, 16);
    out.put(bits, 8);
    out.put(use_vq, 8);
    out.put(w.size(), 32);
    std::uint64_t raw;
    std::memcpy(&raw, &scale, sizeof(raw));
    out.put(raw, 64);

    // W80 uses one folded prototype for adjacent pairs.
    // Squared distance to their folded mean gives the same optimal index
    // as the sum of the individual squared distances to that prototype.
    std::vector<Pair> points(w.size() / (2 * layout.pairs));
    for (std::size_t i = 0; i < w.size(); i += 2) {
        double x = w[i] / scale, y = w[i + 1] / scale;
        if (!use_vq) {
            x = std::abs(x);
            y = std::abs(y);
            if (x < y) std::swap(x, y);
        }
        Pair& p = points[i / (2 * layout.pairs)];
        p.x += x / layout.pairs;
        p.y += y / layout.pairs;
    }
    auto book = fit(points, layout.cells);
    for (Pair& cell : book) {
        for (double* x : {&cell.x, &cell.y}) {
            const unsigned word = use_vq ? std::lround(*x * 32767) + 32767
                                         : std::lround(*x * 65535);
            out.put(word, 16);
            *x = decode(word, use_vq);
        }
    }
    for (std::size_t i = 0; i < points.size(); ++i) {
        out.put(nearest(points[i], book), layout.width);
        if (use_vq) continue;
        for (unsigned j = 0; j < layout.pairs; ++j) {
            const auto p = 2 * (i * layout.pairs + j);
            out.put(std::abs(w[p]) < std::abs(w[p + 1]), 1);
            out.put(w[p] < 0, 1);
            out.put(w[p + 1] < 0, 1);
        }
    }
    out.bit = (layout.bytes - 4) * 8;
    out.put(checksum(packet), 32);
    return packet;
}

inline std::vector<double> unpack(const Packed& packet) {
    using namespace detail;
    require(packet.bytes.size() >= 20);
    Reader tail{packet, (packet.bytes.size() - 4) * 8};
    require(tail.get(32) == checksum(packet));
    Reader in{packet};
    require(in.get(16) == 0x314d);
    const unsigned bits = in.get(8), vq = in.get(8);
    const std::size_t n = in.get(32);
    const Layout layout(n, bits, vq);
    require(packet.bytes.size() == layout.bytes);
    const auto raw = in.get(64);
    double scale;
    std::memcpy(&scale, &raw, sizeof(scale));
    require(std::isfinite(scale) && scale > 0);
    std::vector<Pair> book(layout.cells);
    for (Pair& cell : book) {
        cell.x = decode(in.get(16), vq) * scale;
        cell.y = decode(in.get(16), vq) * scale;
        require(vq || cell.x >= cell.y);
    }
    std::vector<double> w(n);
    for (std::size_t i = 0; i < n; i += 2 * layout.pairs) {
        const unsigned c = in.get(layout.width);
        require(c < layout.cells);
        for (unsigned j = 0; j < layout.pairs; ++j) {
            Pair p = book[c];
            if (!vq) {
                if (in.get(1)) std::swap(p.x, p.y);
                if (in.get(1)) p.x = -p.x;
                if (in.get(1)) p.y = -p.y;
            }
            w[i + 2*j] = p.x;
            w[i + 2*j + 1] = p.y;
        }
    }
    const auto padding = (layout.bytes - 4) * 8 - in.bit;
    require(padding < 8 && in.get(padding) == 0);
    return w;
}

} // namespace codec
#endif
