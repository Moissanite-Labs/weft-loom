#ifndef FORGE_HPP
#define FORGE_HPP

#include <gmpxx.h>

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <stdexcept>
#include <vector>

namespace forge {
using Bytes = std::vector<std::uint8_t>;
using Group = std::vector<unsigned>;
using Row = std::vector<mpq_class>;
using Matrix = std::vector<Row>;

// The first index occupies the least significant bits of the first byte.
inline Bytes pack(const Group& ids, unsigned bits) {
    if (bits < 2 || bits > 5 || ids.size() != 64)
        throw std::invalid_argument("invalid group");
    Bytes out(8*bits);
    for (unsigned i = 0; i < 64; ++i) {
        if (ids[i] >= (1u << bits)) throw std::invalid_argument("invalid index");
        const unsigned pos = i*bits/8, offset = i*bits%8;
        out[pos] |= ids[i] << offset;
        if (offset + bits > 8) out[pos+1] |= ids[i] >> (8-offset);
    }
    return out;
}

inline Group unpack(const Bytes& bytes, unsigned bits) {
    if (bits < 2 || bits > 5 || bytes.size() != 8*bits)
        throw std::invalid_argument("invalid byte span");
    Group ids(64);
    for (unsigned i = 0; i < 64; ++i) {
        const unsigned pos = i*bits/8, offset = i*bits%8;
        unsigned word = bytes[pos];
        if (offset + bits > 8) word |= unsigned(bytes[pos+1]) << 8;
        ids[i] = (word >> offset) & ((1u << bits)-1);
    }
    return ids;
}

inline Row levels(unsigned bits) {
    Row positive;
    if (bits == 3) {
        positive = {mpq_class("4415224230874709/18014398509481984"),
                    mpq_class("6809490194596255/9007199254740992"),
                    mpq_class("756553666578469/562949953421312"),
                    mpq_class("4845750926320771/2251799813685248")};
    } else if (bits == 4) {
        positive = {mpq_class("263/2048"), mpq_class("1589/4096"),
                    mpq_class("1345/2048"), mpq_class("965/1024"),
                    mpq_class("643/512"), mpq_class("1657/1024"),
                    mpq_class("1059/512"), mpq_class("1399/512")};
    } else {
        throw std::invalid_argument("expected scalar LUT3 or LUT4");
    }
    Row table;
    table.reserve(2*positive.size());
    for (auto it = positive.rbegin(); it != positive.rend(); ++it) table.push_back(-*it);
    table.insert(table.end(), positive.begin(), positive.end());
    return table;
}

inline mpq_class gain(unsigned code) {
    if (code >= 31*512) throw std::invalid_argument("unsupported mode or gain");
    const unsigned exponent = code/512;
    mpq_class result(code%512 + (exponent ? 512 : 0));
    if (exponent < 24) result /= 1u << (24 - std::max(1u, exponent));
    else result *= 1u << (exponent - 24);
    return result;
}

namespace detail {
inline std::uint32_t little(const Bytes& b, std::size_t start, unsigned n) {
    std::uint32_t value = 0;
    for (unsigned i = 0; i < n; ++i)
        value |= std::uint32_t(b.at(start+i)) << (8*i);
    return value;
}

// CRC-32 covers the first twenty bytes and the body, omitting its own field.
inline std::uint32_t checksum(const Bytes& b) {
    std::uint32_t crc = 0xffffffffu;
    for (std::size_t i = 0; i < b.size(); ++i) {
        if (i >= 20 && i < 24) continue;
        crc ^= b[i];
        for (unsigned j = 0; j < 8; ++j)
            crc = (crc >> 1) ^ ((crc & 1u) ? 0xedb88320u : 0u);
    }
    return ~crc;
}
}  // namespace detail

// Return the nominal dense matrix in row order. Bias and uncertainty are
// separate IR fields and have no representation in this scalar file format.
inline Matrix sm4_decode(const Bytes& b) {
    if (b.size() < 24) throw std::invalid_argument("short header");
    const unsigned bits = b[4];
    const auto rows = detail::little(b, 8, 4), cols = detail::little(b, 12, 4);
    if (b[0] != 'S' || b[1] != 'M' || b[2] != '4' || b[3] != 'A' || b[5] != 0 ||
        detail::little(b, 6, 2) != 64 || !rows || !cols || cols%64)
        throw std::invalid_argument("unsupported header");
    const auto table = levels(bits);
    const auto groups = std::uint64_t(rows)*(cols/64);
    const auto stride = 8*bits;
    if (b.size()-24 != groups*(2+stride)) throw std::invalid_argument("length");
    if (detail::little(b, 20, 4) != detail::checksum(b))
        throw std::invalid_argument("checksum");
    Matrix out(rows);
    for (std::size_t k = 0; k < groups; ++k) {
        const auto scale = gain(detail::little(b, 24+2*k, 2));
        const auto begin = b.begin() + (24+2*groups+stride*k);
        const auto ids = unpack(Bytes(begin, begin+stride), bits);
        auto& row = out[k/(cols/64)];
        for (unsigned index : ids) row.push_back(table[index]*scale);
    }
    return out;
}
}  // namespace forge
#endif
