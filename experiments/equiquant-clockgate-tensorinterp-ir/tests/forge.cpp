#include "../src/forge.hpp"

#include <fstream>
#include <iostream>
#include <iterator>
#include <string>

namespace {
using forge::Bytes;
using forge::Group;

void check(bool condition) {
    if (!condition) throw std::runtime_error("interchange mismatch");
}

template<class F> void rejects(F f) {
    try { f(); }
    catch (const std::invalid_argument&) { return; }
    throw std::runtime_error("accepted invalid payload");
}

Bytes hex(const std::string& text) {
    Bytes data;
    check(text.size()%2 == 0);
    for (std::size_t i = 0; i < text.size(); i += 2)
        data.push_back(std::stoul(text.substr(i, 2), nullptr, 16));
    return data;
}

void self_test() {
    // Independent reference values from pack, sm4_encode and weights in forge.py.
    const std::string packed[] = {
        "1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b",
        "537097537097537097537097537097537097537097537097",
        "a3816f4d2b09e7c5a3816f4d2b09e7c5a3816f4d2b09e7c5a3816f4d2b09e7c5",
        "4345fc4da35b24787d615307f46c274b66705ce54345fc4da35b24787d615307f46c274b66705ce5"
    };
    for (unsigned bits = 2; bits <= 5; ++bits) {
        Group ids;
        for (unsigned j = 0; j < 64; ++j) ids.push_back((7*j+3)%(1u << bits));
        const auto raw = hex(packed[bits-2]);
        check(forge::pack(ids, bits) == raw && forge::unpack(raw, bits) == ids);
        ids.back() = 1u << bits;
        rejects([&] { forge::pack(ids, bits); });
        rejects([&] { forge::unpack(Bytes(raw.size()-1), bits); });
    }
    rejects([] { forge::pack(Group(63), 4); });
    rejects([] { forge::pack(Group(64), 6); });
    rejects([] { forge::unpack(Bytes(8), 1); });
    check(forge::gain(0) == 0 && forge::gain(512) == mpq_class("1/16384"));
    check(forge::gain(31*512-1) == 65472);
    const std::string heads[] = {
        "534d34410300400001000000400000006b293501c61520650300",
        "534d34410400400001000000400000006b293501dedc6f52111e"
    };
    const std::vector<std::string> first_half[] = {
        {"-13245672692624127/151115727451828646838272",
         "-20428470583788765/75557863725914323419136",
         "-2269660999735407/4722366482869645213696",
         "-14537252778962313/18889465931478580854784"},
        {"-340147/262144", "711505/1048576", "-560211/262144", "139127/1048576",
         "740071/262144", "-840581/2097152", "876553/524288", "-510485/524288"}
    };
    for (unsigned i = 0; i < 2; ++i) {
        const auto blob = hex(heads[i]+packed[i+1]);
        const auto w = forge::sm4_decode(blob);
        check(w.size() == 1 && w[0].size() == 64);
        const auto half = first_half[i].size();
        for (unsigned j = 0; j < 64; ++j) {
            const auto k = j%(2*half);
            const mpq_class v(first_half[i][k < half ? k : 2*half-1-k]);
            check(w[0][j] == (k < half ? v : -v));
        }
        for (std::size_t j = 0; j < blob.size(); ++j) {
            auto tampered = blob;
            tampered[j] ^= 1;
            rejects([&] { forge::sm4_decode(tampered); });
        }
        for (std::size_t size : {std::size_t(23), blob.size()-1, blob.size()+1}) {
            auto truncated = blob;
            truncated.resize(size);
            rejects([&] { forge::sm4_decode(truncated); });
        }
    }
    // Reserved gain with a valid CRC, so rejection requires a semantic check.
    rejects([&] {
        forge::sm4_decode(hex("534d34410300400001000000400000006b2935019d6e9e38003e"+packed[1]));
    });
}
}  // namespace

int main(int argc, char** argv) {
    try {
        self_test();
        if (argc == 1) return 0;
        if (argc != 2) throw std::invalid_argument("expected one file");
        std::ifstream stream(argv[1], std::ios::binary);
        if (!stream) throw std::runtime_error("cannot open payload");
        const Bytes data{std::istreambuf_iterator<char>(stream), std::istreambuf_iterator<char>()};
        if (stream.bad()) throw std::runtime_error("read failed");
        for (const auto& row : forge::sm4_decode(data)) {
            for (std::size_t i = 0; i < row.size(); ++i)
                std::cout << (i ? " " : "") << row[i];
            std::cout << '\n';
        }
        return std::cout ? 0 : 1;
    } catch (const std::exception& e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
