#pragma once

#include <array>
#include <cstddef>
#include <optional>
#include <string_view>

// Conjunto de parámetros de SLH-DSA. La disposición de la firma (FIPS 205, §9.1) es
//   R (n) | SIG_FORS (k·(1+a)·n) | SIG_HT (d·(len+h')·n)
struct ParamSet {
    std::string_view name;
    int n, h, d, hp, a, k;

    constexpr std::size_t wots_len() const { return 2 * n + 3; }
    constexpr std::size_t r_size() const { return n; }
    constexpr std::size_t fors_size() const { return std::size_t(k) * (1 + a) * n; }
    constexpr std::size_t xmss_size() const { return (wots_len() + hp) * n; }
    constexpr std::size_t ht_size() const { return d * xmss_size(); }
    constexpr std::size_t signature_size() const { return r_size() + fors_size() + ht_size(); }
};

// FIPS 205, Tabla 2. Los tamaños son los mismos para SHA2 y SHAKE.
inline constexpr std::array<ParamSet, 6> kParamSets{{
    {"128s", 16, 63, 7, 9, 12, 14},
    {"128f", 16, 66, 22, 3, 6, 33},
    {"192s", 24, 63, 7, 9, 14, 17},
    {"192f", 24, 66, 22, 3, 8, 33},
    {"256s", 32, 64, 8, 8, 14, 22},
    {"256f", 32, 68, 17, 4, 9, 35},
}};

static_assert(kParamSets[0].signature_size() == 7856);
static_assert(kParamSets[1].signature_size() == 17088);
static_assert(kParamSets[2].signature_size() == 16224);
static_assert(kParamSets[3].signature_size() == 35664);
static_assert(kParamSets[4].signature_size() == 29792);
static_assert(kParamSets[5].signature_size() == 49856);

// Los seis tamaños de firma son distintos, así que el tamaño identifica el conjunto.
constexpr std::optional<ParamSet> param_set_for_signature(std::size_t size) {
    for (const ParamSet& p : kParamSets) {
        if (p.signature_size() == size) return p;
    }
    return std::nullopt;
}
