// Read-only adapter to the released AVX2 evaluator. No training or device code.
#include <memory>
#include "pdec_v3_fast.h"
using Model = pdec3fast::FastModelData;
using Eval = pdec3fast::PdecV3FastEvaluator;
static std::unique_ptr<Eval> evaluator;

extern "C" int load_s7(const char *file) {
    try {
        auto model = std::make_shared<Model>();
        model->Load(file, 11, 11);
        evaluator = std::make_unique<Eval>(model);
        return evaluator->StateFloats();
    } catch (...) {
        return -1;
    }
}

extern "C" void run_s7(const uint8_t *ct, const float *initial, float *state, int cold_ticks) {
    float logits[121], value;
    // Cold K1=24, K2=4+4. Otherwise hold S and take one A then one B tick.
    evaluator->Run(ct, initial, initial ? 0 : 24, initial ? 2 : cold_ticks, logits, &value, nullptr, state);
}

#include <random>
extern "C" void start_vectors(int stage, float *out) {
    std::mt19937_64 rng(777ULL + 131ULL * stage);
    std::normal_distribution<float> nd(0.f, 1.f);
    constexpr int size = 121*112;
    for (int b = 0; b < 16; ++b) {
        double norm2 = 0;
        for (int i = 0; i < size; ++i) {
            float x = nd(rng);
            norm2 += double(x)*x;
            // CUDA [site,channel] to AVX2 [channel,site]
            out[(i%112)*121+i/112] = x;
        }
        float inv = float(1/std::sqrt(norm2));
        for (int i = 0; i < size; ++i) out[i] *= inv;
        out += size;
    }
}
