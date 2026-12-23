#pragma once

// Implementación didáctica de XMSS con SHA-256, nodos de 32 bytes y parámetro de Winternitz 16.
// Guarda el árbol completo en memoria y no está pensada para producción.

#include <array>
#include <cstdint>
#include <span>
#include <vector>

namespace xmss {

inline constexpr int N = 32;      ///< Bytes de cada nodo y de cada salida del hash
inline constexpr int W = 16;      ///< Parámetro de Winternitz
inline constexpr int LEN1 = 64;   ///< Dígitos del resumen del mensaje
inline constexpr int LEN2 = 3;    ///< Dígitos del checksum
inline constexpr int LEN = LEN1 + LEN2;

using Node = std::array<std::uint8_t, N>;
using Digits = std::array<int, LEN>;

struct PublicKey {
    int h = 0;
    Node root{};
    Node pub_seed{};
};

/** @brief Clave privada de XMSS, que incluye el índice de la próxima hoja libre. */
struct PrivateKey {
    int h = 0;
    std::uint32_t next_index = 0;
    Node sk_seed{}, sk_prf{}, pub_seed{}, root{};
    std::vector<Node> tree;  ///< Todos los nodos del árbol, por niveles y con las hojas primero

    std::uint64_t capacity() const { return std::uint64_t(1) << h; }
    std::uint64_t remaining() const { return capacity() - next_index; }
    PublicKey public_key() const { return {h, root, pub_seed}; }
};

struct Signature {
    std::uint32_t index = 0;
    Node r{};
    std::array<Node, LEN> wots{};
    std::vector<Node> auth;  ///< Camino de autenticación, con un nodo por nivel
};

/**
 * @brief Calcula el tamaño de una firma XMSS.
 * @param h Altura del árbol.
 * @return Bytes del índice, del valor aleatorio, de las cadenas WOTS+ y del camino de autenticación.
 */
constexpr std::size_t signature_size(int h) { return 4 + N + std::size_t(LEN) * N + std::size_t(h) * N; }
constexpr std::size_t public_key_size() { return 2 * N; }

PrivateKey keygen(int h);

/**
 * @brief Firma con la siguiente hoja libre y avanza el índice.
 * @param key Clave privada, cuyo índice se incrementa.
 * @param message Mensaje a firmar.
 * @return La firma. Lanza una excepción si la clave está agotada.
 */
Signature sign(PrivateKey& key, std::span<const std::uint8_t> message);

/**
 * @brief Firma con un índice dado sin modificar el estado, como un dispositivo restaurado.
 * @param key Clave privada.
 * @param index Índice de la hoja que se usa.
 * @param message Mensaje a firmar.
 * @return La firma.
 */
Signature sign_at(const PrivateKey& key, std::uint32_t index, std::span<const std::uint8_t> message);

bool verify(const PublicKey& pk, std::span<const std::uint8_t> message, const Signature& sig);

// Funciones expuestas para el ataque de reutilización de índices

/**
 * @brief Calcula el resumen del mensaje que firma XMSS.
 * @param r Valor aleatorio de la firma.
 * @param root Raíz del árbol.
 * @param index Índice de la hoja.
 * @param message Mensaje.
 * @return El resumen de 32 bytes.
 */
Node hash_message(const Node& r, const Node& root, std::uint32_t index, std::span<const std::uint8_t> message);

/**
 * @brief Separa el resumen en dígitos y añade los del checksum.
 * @param message_hash Resumen del mensaje.
 * @return Los 64 dígitos del resumen seguidos de los 3 del checksum.
 */
Digits digits(const Node& message_hash);

/**
 * @brief Avanza una cadena WOTS+ un número de pasos.
 * @param pk Clave pública.
 * @param index Índice de la hoja.
 * @param chain Número de la cadena dentro de la hoja.
 * @param x Valor de la cadena en la posición inicial.
 * @param start Posición inicial.
 * @param steps Pasos que se avanzan.
 * @return El valor de la cadena en la posición start + steps.
 */
Node chain(const PublicKey& pk, std::uint32_t index, int chain, Node x, int start, int steps);

}  // namespace xmss
