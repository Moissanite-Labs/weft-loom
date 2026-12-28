// Exact cross-language harness for the public header.
#include "equiquant.hpp"

#include <iostream>
#include <stdexcept>

namespace {
using namespace equiquant;

void require(bool ok) {
    if (!ok) throw std::logic_error("anti-flip self-test failed");
}

void self_test() {
    const Matrix w = {{5, 2}, {2, 2}}, q = {{5, 0}, {2, 2}};
    const Matrix h = {{2, 0}, {0, 2}}, zero(2, Vector(2));
    require(anti_flip(w, q, {{1, 1}}, h, zero, 0).accepted);
    require(anti_flip(w, q, {{1, 2}}, h, zero, 0).reason == "margin");
    require(anti_flip(w, w, {{1, 2}}, zero, zero, 0).reason == "metric");
    require(anti_flip(w, w, {{1, 2}}, h, {{1, 1}, {1, 1}}, ratio(1, 2)).reason
            == "spectrum");
    require(anti_flip(w, w, {{1, 2}}, h, {{1, 0}, {0, -1}}, ratio(1, 2)).accepted);
    require(quantize(zero, 2).decode() == zero);
    const auto ladder = guarded_ladder({{-15, 9, 1}, {6, -11, 1}}, {{1400, 1700, 0}},
                                      {{2, 1, 0}, {1, 2, 0}, {0, 0, 2}},
                                      {{0, ratio(1, 4), 0}, {ratio(1, 4), 0, 0}, {0, 0, 0}},
                                      ratio(1, 4), {4, 3, 2}, {{100, 100, 0}});
    require(ladder.at(3) && ladder.at(3)->bits == 2);
    require(ladder.at(4) && ladder.at(4)->bits == 4);
}

Matrix read_matrix(unsigned rows, unsigned columns) {
    Matrix result(rows, Vector(columns));
    for (auto& row : result)
        for (auto& entry : row) {
            if (!(std::cin >> entry) || entry.get_den() == 0)
                throw std::invalid_argument("invalid rational");
            entry.canonicalize();
        }
    return result;
}
}  // namespace

int main() {
    using namespace equiquant;
    self_test();
    unsigned classes, dim, samples, bits, training;
    Rational rho;
    while (std::cin >> classes >> dim >> samples >> bits >> training >> rho) {
        if (rho.get_den() == 0) return 2;
        rho.canonicalize();
        const auto w = read_matrix(classes, dim);
        const auto x = read_matrix(samples, dim);
        const auto cal = read_matrix(training, dim);
        const auto h = read_matrix(dim, dim);
        const auto delta = read_matrix(dim, dim);
        const auto q = quantize(w, bits, cal);
        const auto cert = anti_flip(w, q, x, h, delta, rho);
        std::cout << cert.reason << " " << q.scale;
        for (const auto& entry : q.levels) std::cout << " " << entry;
        for (const auto& row : q.codes)
            for (const auto& code : row) std::cout << " " << code;
        if (cert.reason == "margin")
            std::cout << " " << cert.sample << " " << cert.winner << " " << cert.rival
                      << " " << cert.lhs << " " << cert.rhs;
        std::cout << "\n";
    }
    return std::cin.eof() ? 0 : 2;
}
