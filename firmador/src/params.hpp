#pragma once

#include <array>
#include <cstddef>
#include <optional>
#include <string_view>

/**
 * @brief Conjunto de parámetros de SLH-DSA.
 *
 * La firma contiene el valor aleatorio, la firma de pocos usos y la firma del hiperárbol, en ese orden.
 */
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

/** @brief Los seis conjuntos de parámetros del estándar, iguales con SHA-2 y con SHAKE. */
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

/**
 * @brief Identifica el conjunto de parámetros por el tamaño de la firma.
 * @param size Tamaño de la firma en bytes.
 * @return El conjunto con ese tamaño, o vacío si ninguno coincide.
 */
constexpr std::optional<ParamSet> param_set_for_signature(std::size_t size) {
    for (const ParamSet& p : kParamSets) {
        if (p.signature_size() == size) return p;
    }
    return std::nullopt;
}
