#pragma once

#include <algorithm>
#include <cmath>
#include <numeric>
#include <random>
#include <stdexcept>
#include <vector>

namespace base {

using IDs = std::vector<int>;
using Vec = std::vector<double>;

// Both models receive the raw sequence and the final answer. For addition,
// marginalise every monotone placement of the answer digits in the input.
// Blank does not consume a digit. Consecutive equal digits stay distinct.
class Net {
    int v, c, out;
    bool att, add;
    int groups = 0, width = 0, nb = 0;
    int key = 0, self = 0, values = 0, output = 0, bias = 0;
    Vec w, g;
    std::mt19937 rng;

    // Attention uses scalar keys, a learned query (absorbed into the keys),
    // geometric recency bias and a learned diagonal bias for each token.
    // Commute the linear output projection through the weighted sum, so
    // the values only need a matrix multiplication once per training batch.
    Vec projected, dg, kexp, qexp, decay;
    int begin(int h) const { return h * width / groups; }

    void project() {
        if (!att) return;
        std::fill(projected.begin(), projected.end(), 0.0);
        for (int i = 0; i < v * groups; ++i) {
            kexp[i] = std::exp(w[key + i]);
            qexp[i] = std::exp(w[self + i]);
            const int h = i / v, x = i % v;
            double *p = &projected[static_cast<std::size_t>(i) * out];
            for (int j = begin(h); j < begin(h + 1); ++j) {
                const double a = w[values + x * width + j];
                for (int o = 0; o < out; ++o)
                    p[o] += a * w[output + j * out + o];
            }
        }
    }

    void unproject() {
        if (!att) return;
        for (int i = 0; i < v * groups; ++i) {
            const int h = i / v, x = i % v;
            for (int j = begin(h); j < begin(h + 1); ++j) {
                const int vi = values + x * width + j;
                double dv = 0.0;
                for (int o = 0; o < out; ++o) {
                    const int oi = output + j * out + o;
                    const double gradient = dg[i * out + o];
                    g[oi] += gradient * w[vi];
                    dv += gradient * w[oi];
                }
                g[vi] += dv;
            }
        }
    }

    // A full-history attention head has an exact constant-size accumulator.
    // The diagonal bias only applies at the current position.
    void attend(const IDs& x, Vec& z) const {
        const int n = static_cast<int>(x.size());
        Vec sum(out);
        for (int h = 0; h < groups; ++h) {
            std::fill(sum.begin(), sum.end(), 0.0);
            double norm = 0.0;
            for (int t = 0; t < n; ++t) {
                const int i = h * v + x[t];
                const double k = kexp[i], q = qexp[i];
                const double *p = &projected[static_cast<std::size_t>(i) * out];
                if (add || t == n - 1) {
                    double *row = &z[add ? t * out : 0];
                    const double inv = 1.0 / (norm + k * q);
                    for (int o = 0; o < out; ++o)
                        row[o] += (sum[o] + k * q * p[o]) * inv;
                }
                norm = (norm + k) * decay[h];
                for (int o = 0; o < out; ++o)
                    sum[o] = (sum[o] + k * p[o]) * decay[h];
            }
        }
    }

    // The explicit attention weights are needed only on short training
    // sequences. Differentiate the normalised weighted average directly.
    void back_attention(const IDs& x, const Vec& dz) {
        const int n = static_cast<int>(x.size());
        Vec mass(n), dot(n);
        for (int h = 0; h < groups; ++h) {
            for (int t = add ? 0 : n - 1; t < n; ++t) {
                const double *row = &dz[add ? t * out : 0];
                double norm = 0.0, mean = 0.0, scale = 1.0;
                for (int s = t; s >= 0; --s) {
                    const int i = h * v + x[s];
                    mass[s] = scale * kexp[i] * (s == t ? qexp[i] : 1.0);
                    scale *= decay[h];
                    norm += mass[s];
                    dot[s] = std::inner_product(row, row + out, &projected[static_cast<std::size_t>(i) * out], 0.0);
                    mean += mass[s] * dot[s];
                }
                mean /= norm;
                for (int s = 0; s <= t; ++s) {
                    const int i = h * v + x[s];
                    const double a = mass[s] / norm, d = a * (dot[s] - mean);
                    g[key + i] += d;
                    if (s == t) g[self + i] += d;
                    for (int o = 0; o < out; ++o) dg[i * out + o] += a * row[o];
                }
            }
        }
    }

    // MLP features are one-hot vectors at recent lags and a normalised
    // histogram for all older tokens. Cache the linear image of the sum.
    void mlp(const IDs& x, Vec& z, Vec& activations) const {
        const int n = static_cast<int>(x.size());
        Vec history(width);
        for (int t = 0; t < n; ++t) {
            const int last = groups - 1, count = t - last + 1;
            if (count > 0) {
                const double *old = &w[static_cast<std::size_t>(v * last + x[t - last]) * width];
                for (int j = 0; j < width; ++j) history[j] += old[j];
            }
            if (!add && t != n - 1) continue;
            double *a = &activations[add ? t * width : 0];
            double *row = &z[add ? t * out : 0];
            for (int j = 0; j < width; ++j)
                a[j] = (j < nb ? w[bias + j] : 0.0) + history[j] / std::max(1, count);
            for (int lag = 0; lag < last && lag <= t; ++lag) {
                const double *p = &w[static_cast<std::size_t>(v * lag + x[t - lag]) * width];
                for (int j = 0; j < width; ++j) a[j] += p[j];
            }
            for (int j = 0; j < width; ++j) {
                a[j] /= std::sqrt(1.0 + a[j] * a[j]);
                for (int o = 0; o < out; ++o) row[o] += a[j] * w[output + j * out + o];
            }
        }
    }

    void back_mlp(const IDs& x, const Vec& dz, const Vec& activations) {
        const int n = static_cast<int>(x.size());
        Vec da(width);
        for (int t = add ? 0 : n - 1; t < n; ++t) {
            const double *row = &dz[add ? t * out : 0];
            const double *a = &activations[add ? t * width : 0];
            for (int j = 0; j < width; ++j) {
                double d = 0.0;
                for (int o = 0; o < out; ++o) {
                    const int index = output + j * out + o;
                    d += row[o] * w[index];
                    g[index] += a[j] * row[o];
                }
                const double r = 1.0 - a[j] * a[j];
                da[j] = d * r * std::sqrt(std::max(0.0, r));
                if (j < nb) g[bias + j] += da[j];
            }
            for (int lag = 0; lag <= t; ++lag) {
                const int slot = std::min(lag, groups - 1);
                double *p = &g[static_cast<std::size_t>(slot * v + x[t - lag]) * width];
                const double a0 = slot == groups - 1 ? 1.0 / (t - slot + 1) : 1.0;
                for (int j = 0; j < width; ++j) p[j] += a0 * da[j];
            }
        }
    }

    int bias_offset() const { return att ? bias : bias + nb; }
    int bias_count() const { return att ? nb : out; }

    Vec logits(const IDs& x, Vec& a) const {
        if (x.empty()) throw std::invalid_argument("empty baseline input");
        for (int i : x)
            if (i < 0 || i >= v) throw std::out_of_range("token");
        const int rows = add ? static_cast<int>(x.size()) : 1;
        Vec z(static_cast<std::size_t>(rows) * out);
        for (int t = 0; t < rows; ++t)
            for (int o = 0; o < bias_count(); ++o)
                z[t * out + o] = w[bias_offset() + o];
        if (att) attend(x, z);
        else {
            a.resize(static_cast<std::size_t>(width) * rows);
            mlp(x, z, a);
        }
        return z;
    }

    static void normalise(double *p, int count) {
        const double peak = *std::max_element(p, p + count);
        double sum = 0;
        for (int i = 0; i < count; ++i) sum += (p[i] = std::exp(p[i] - peak));
        for (int i = 0; i < count; ++i) p[i] /= sum;
    }

    // Replace logits by the gradient of the negative log likelihood.
    double objective(Vec& z, const IDs& y) const {
        const int m = static_cast<int>(y.size()) - 1;
        if (m < 0) throw std::invalid_argument("empty baseline target");
        double loss = 0.0;
        if (!add) {
            if ((m + 1) * c != out) throw std::invalid_argument("target size");
            for (int j = 0; j <= m; ++j) {
                if (y[j] < 0 || y[j] >= c) throw std::invalid_argument("class");
                normalise(&z[static_cast<std::size_t>(j) * c], c);
                double& p = z[j * c + y[j]];
                loss -= std::log(p);
                p -= 1.0;
            }
        } else {
            const int n = static_cast<int>(z.size()) / out;
            if (m > n || y[m] < 0 || y[m] > 1) throw std::invalid_argument("addition label");
            for (int j = 0; j < m; ++j)
                if (y[j] < 0 || y[j] >= 10) throw std::invalid_argument("digit");
            const int stride = m + 1;
            Vec alpha(static_cast<std::size_t>(n + 1) * stride), beta(stride);
            alpha[0] = 1.0;
            for (int t = 0; t < n; ++t) {
                double *p = &z[static_cast<std::size_t>(t) * out];
                normalise(p, 11);
                if (t < n - 1) p[11] = p[12] = 0.0;
                double *a = &alpha[static_cast<std::size_t>(t) * stride];
                for (int j = 0; j <= m; ++j)
                    a[stride + j] = a[j] * p[10] + (j ? a[j - 1] * p[y[j - 1]] : 0.0);
            }
            const double total = alpha.back();
            if (!(total > 0)) throw std::runtime_error("alignment underflow");
            beta[m] = 1.0;
            for (int t = n - 1; t >= 0; --t) {
                double *p = &z[static_cast<std::size_t>(t) * out];
                double posterior[11]{};
                for (int j = 0; j <= m; ++j) {
                    const double blank = p[10] * beta[j];
                    const double digit = j < m ? p[y[j]] * beta[j + 1] : 0.0;
                    const double a = alpha[t * stride + j] / total;
                    posterior[10] += a * blank;
                    if (j < m) posterior[y[j]] += a * digit;
                    beta[j] = blank + digit;
                }
                for (int j = 0; j <= 10; ++j) p[j] -= posterior[j];
            }
            double *carry = &z[(n - 1) * out + 11];
            normalise(carry, 2);
            loss = -std::log(total) - std::log(carry[y[m]]);
            carry[y[m]] -= 1.0;
        }
        const double normalizer = add ? z.size() / out + 1 : m + 1;
        for (double& d : z) d /= normalizer;
        return loss / normalizer;
    }

    void zero() {
        std::fill(g.begin(), g.end(), 0.0);
        std::fill(dg.begin(), dg.end(), 0.0);
    }

    double loss(const IDs& x, const IDs& y, bool backward) {
        Vec a;
        Vec dz = logits(x, a);
        const double value = objective(dz, y);
        if (backward) {
            for (int i = 0; i < static_cast<int>(dz.size()); i += out)
                for (int j = 0; j < bias_count(); ++j) g[bias_offset() + j] += dz[i + j];
            if (att) back_attention(x, dz);
            else back_mlp(x, dz, a);
        }
        return value;
    }

public:
    Net(int task, int vocab, int budget, bool attention, int seed)
        : v(vocab), c(task == 0 ? 4 : task == 1 ? 5 : 2),
          out(task == 0 ? 16 : task == 1 ? 25 : task == 2 ? 8 : 13),
          att(attention), add(task == 3), rng(seed) {
        if (v <= 0 || task < 0 || task > 3) throw std::invalid_argument("model dimensions");
        // Maximise useful parameters under the budget. Vary the number of
        // heads or lag slots, then allocate the residual to biases.
        int used = -1;
        for (int h = 16; h >= (att ? 4 : 8); --h) {
            const int fixed = att ? 2 * h * v : out;
            const int unit = att ? v + out : h * v + out;
            const int d = (budget - fixed) / unit;
            if (d < h) continue;
            const int b = std::min(budget - fixed - d * unit, att ? out : d);
            const int count = fixed + d * unit + b;
            if (count > used) {
                groups = h;
                width = d;
                used = count;
                nb = b;
            }
        }
        if (used <= 0) throw std::invalid_argument("budget too small");
        w.resize(used);
        g.resize(used);
        if (att) {
            self = groups * v;
            values = 2 * self;
            projected.resize(static_cast<std::size_t>(self) * out);
            dg.resize(projected.size());
            kexp.resize(self);
            qexp.resize(self);
            for (int h = 0; h < groups; ++h)
                decay.push_back(std::exp(-3.0 * h * h / ((groups - 1.0) * (groups - 1.0))));
        }
        output = values + (att ? v : groups * v) * width;
        bias = output + width * out;
        std::normal_distribution<double> normal;
        for (int i = 0; i < bias; ++i)
            w[i] = normal(rng) * (i < output ? 0.18 : 1.0 / std::sqrt(width));
        project();
    }

    int size() const { return static_cast<int>(w.size()); }

    double check(const IDs& x, const IDs& y) {
        zero();
        loss(x, y, true);
        unproject();
        // Check each parameter block in its steepest nonzero direction.
        double worst = 0.0;
        const Vec original = w;
        const IDs cuts = att ? IDs{0, self, values, output, bias, size()}
                             : IDs{0, output, bias, bias + nb, size()};
        for (int b = 1; b < static_cast<int>(cuts.size()); ++b) {
            const int left = cuts[b - 1], right = cuts[b];
            const double norm = std::sqrt(std::inner_product(
                g.begin() + left, g.begin() + right, g.begin() + left, 0.0));
            if (!std::isfinite(norm)) throw std::runtime_error("gradient is not finite");
            if (norm == 0.0) continue;
            auto trial = [&](double step) {
                for (int i = left; i < right; ++i) w[i] = original[i] + step * g[i] / norm;
                project();
                return loss(x, y, false);
            };
            constexpr double step = 1e-5;
            const double plus = trial(step), minus = trial(-step);
            const double err = std::abs((plus - minus) / (2.0 * step) - norm);
            if (!std::isfinite(err)) throw std::runtime_error("finite difference failed");
            worst = std::max(worst, err);
            w = original;
        }
        project();
        return worst;
    }

    double train(const std::vector<IDs>& xs, const std::vector<IDs>& ys) {
        if (xs.empty() || xs.size() != ys.size()) throw std::invalid_argument("training data");
        for (const IDs& x : xs)
            if (x.size() > 16) throw std::invalid_argument("training length");
        Vec first(size()), second(size());
        IDs order(xs.size());
        std::iota(order.begin(), order.end(), 0);
        int step = 0;
        const int count = static_cast<int>(order.size());
        constexpr int batch = 32;
        for (int epoch = 0; epoch < 25; ++epoch) {
            std::shuffle(order.begin(), order.end(), rng);
            for (int start = 0; start < count; start += batch) {
                const int end = std::min(start + batch, count);
                zero();
                for (int p = start; p < end; ++p) {
                    const int i = order[p];
                    loss(xs[i], ys[i], true);
                }
                unproject();
                ++step;
                const double rate = att ? 0.009 : 0.018;
                const double a = rate / (1.0 - std::pow(0.9, step));
                const double b = 1.0 / (1.0 - std::pow(0.999, step));
                for (int j = 0; j < size(); ++j) {
                    const double d = g[j] / (end - start);
                    first[j] = 0.9 * first[j] + 0.1 * d;
                    second[j] = 0.999 * second[j] + 0.001 * d * d;
                    w[j] -= a * first[j] / (std::sqrt(b * second[j]) + 1e-8);
                }
                project();
            }
        }
        double total = 0.0;
        for (int i = 0; i < count; ++i) total += loss(xs[i], ys[i], false);
        if (!std::isfinite(total)) throw std::runtime_error("nonfinite training loss");
        return total / count;
    }

    IDs predict(const IDs& x) const {
        Vec a;
        const Vec z = logits(x, a);
        auto best = [&](int offset, int n) {
            const double *p = &z[offset];
            return static_cast<int>(std::max_element(p, p + n) - p);
        };
        IDs y;
        if (add) {
            for (int i = 0; i < static_cast<int>(z.size()); i += out) {
                const int digit = best(i, 11);
                if (digit != 10) y.push_back(digit);
            }
            y.push_back(best(static_cast<int>(z.size()) - 2, 2));
        } else {
            for (int i = 0; i < out; i += c) y.push_back(best(i, c));
        }
        return y;
    }
};

}  // namespace base
