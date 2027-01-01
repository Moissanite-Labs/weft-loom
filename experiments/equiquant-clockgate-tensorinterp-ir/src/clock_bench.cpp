#include "clockgate.hpp"
#include <chrono>
#include <iostream>
#include <vector>

int main() {
    using namespace clockgate;
    using namespace std::chrono;
    unsigned n;
    while (std::cin >> n) {
        std::vector<Example> data(n);
        for (auto& x : data) {
            for (auto& v : x.initial) std::cin >> v;
            for (auto& v : x.anchor) std::cin >> v;
            for (auto& v : x.keys) std::cin >> v;
        }
        if (!std::cin || n == 0) return 1;
        std::vector<Prediction> out(n);
        for (Method method : {Method::full, Method::l1, Method::fisher,
                              Method::entropy, Method::delta}) {
            // Save each trial's output after timing to keep the work observable.
            for (unsigned repeat = 0; repeat < 7; ++repeat) {
                auto start = steady_clock::now();
                for (unsigned i = 0; i < n; ++i) out[i] = predict(data[i], method);
                auto elapsed = duration_cast<nanoseconds>(steady_clock::now()-start);
                std::cout << elapsed.count();
                for (auto result : out) std::cout << ' ' << 3*result.steps + result.label;
                std::cout << '\n';
            }
        }
    }
    return std::cin.eof() ? 0 : 1;
}
