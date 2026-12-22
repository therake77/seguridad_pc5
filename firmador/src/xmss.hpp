#pragma once

// XMSS (RFC 8391) con SHA-256, n = 32, w = 16: el conjunto XMSS-SHA2_h_256.
//
// Es una implementación didáctica para el experimento: guarda el árbol entero
// en memoria (no usa el algoritmo BDS) y deriva las claves WOTS+ de una semilla
// como hace la implementación de referencia. Basta para medir costos y para
// mostrar qué pasa cuando se reutiliza un índice; no es para producción.

#include <array>
#include <cstdint>
#include <span>
#include <vector>

namespace xmss {

inline constexpr int N = 32;      // bytes de cada nodo / salida de hash
inline constexpr int W = 16;      // parámetro de Winternitz
inline constexpr int LEN1 = 64;   // dígitos del mensaje   (8n / lg w)
inline constexpr int LEN2 = 3;    // dígitos del checksum
inline constexpr int LEN = LEN1 + LEN2;

using Node = std::array<std::uint8_t, N>;
using Digits = std::array<int, LEN>;

struct PublicKey {
    int h = 0;
    Node root{};
    Node pub_seed{};
};

// La clave privada incluye el ESTADO: el índice de la próxima hoja libre.
struct PrivateKey {
    int h = 0;
    std::uint32_t next_index = 0;
    Node sk_seed{}, sk_prf{}, pub_seed{}, root{};
    std::vector<Node> tree;  // todos los nodos, por niveles (hojas primero)

    std::uint64_t capacity() const { return std::uint64_t(1) << h; }
    std::uint64_t remaining() const { return capacity() - next_index; }
    PublicKey public_key() const { return {h, root, pub_seed}; }
};

struct Signature {
    std::uint32_t index = 0;
    Node r{};
    std::array<Node, LEN> wots{};
    std::vector<Node> auth;  // camino de autenticación (h nodos)
};

// idx (4 B) + r + WOTS+ + camino
constexpr std::size_t signature_size(int h) { return 4 + N + std::size_t(LEN) * N + std::size_t(h) * N; }
constexpr std::size_t public_key_size() { return 2 * N; }

PrivateKey keygen(int h);

// Firma con la siguiente hoja libre y avanza el índice. Lanza si la clave se agotó.
Signature sign(PrivateKey& key, std::span<const std::uint8_t> message);

// Firma con un índice dado sin tocar el estado. Sirve para simular lo que hace un
// dispositivo que restauró una copia de seguridad o un clon de la clave.
Signature sign_at(const PrivateKey& key, std::uint32_t index, std::span<const std::uint8_t> message);

bool verify(const PublicKey& pk, std::span<const std::uint8_t> message, const Signature& sig);

// --- Piezas expuestas para el ataque de reutilización de índice ---

// H_msg(r || root || toByte(idx, 32), M)
Node hash_message(const Node& r, const Node& root, std::uint32_t index, std::span<const std::uint8_t> message);

// Dígitos en base w del hash del mensaje más los 3 dígitos del checksum.
Digits digits(const Node& message_hash);

// Avanza `steps` pasos la cadena `chain` de la hoja `index`, empezando en la posición `start`.
Node chain(const PublicKey& pk, std::uint32_t index, int chain, Node x, int start, int steps);

}  // namespace xmss
