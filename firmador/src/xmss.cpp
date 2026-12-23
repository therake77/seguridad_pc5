// Las funciones antiguas de SHA-256 de OpenSSL están obsoletas, pero permiten copiar
// el estado intermedio del hash y así acelerar la función pseudoaleatoria
#define OPENSSL_SUPPRESS_DEPRECATED
#include "xmss.hpp"

#include <openssl/rand.h>
#include <openssl/sha.h>

#include <cstring>
#include <stdexcept>

namespace xmss {

namespace {

// ---------------------------------------------------------------- Direcciones

enum : std::uint32_t { kOts = 0, kLtree = 1, kHashTree = 2 };

/** @brief Dirección de ocho palabras de 32 bits que distingue cada llamada al hash. */
struct Adrs {
    std::uint32_t w[8]{};

    void type(std::uint32_t t) { w[3] = t; w[4] = w[5] = w[6] = w[7] = 0; }
    void ots(std::uint32_t i) { w[4] = i; }
    void ltree(std::uint32_t i) { w[4] = i; }
    void chain(std::uint32_t i) { w[5] = i; }
    void hash(std::uint32_t i) { w[6] = i; }
    void height(std::uint32_t i) { w[5] = i; }
    void index(std::uint32_t i) { w[6] = i; }
    void key_and_mask(std::uint32_t i) { w[7] = i; }

    std::array<std::uint8_t, 32> bytes() const {
        std::array<std::uint8_t, 32> b{};
        for (int i = 0; i < 8; ++i) {
            b[4 * i] = std::uint8_t(w[i] >> 24);
            b[4 * i + 1] = std::uint8_t(w[i] >> 16);
            b[4 * i + 2] = std::uint8_t(w[i] >> 8);
            b[4 * i + 3] = std::uint8_t(w[i]);
        }
        return b;
    }
};

/**
 * @brief Codifica un entero en 32 bytes, con el byte más significativo primero.
 * @param x Entero a codificar.
 * @return Los 32 bytes.
 */
std::array<std::uint8_t, 32> to_byte(std::uint64_t x) {
    std::array<std::uint8_t, 32> b{};
    for (int i = 0; i < 8; ++i) b[31 - i] = std::uint8_t(x >> (8 * i));
    return b;
}

// ---------------------------------------------------------------- Funciones hash
// Las cuatro funciones del estándar aplican SHA-256 a un prefijo distinto, del 0 al 3,
// seguido de la clave y del mensaje. F avanza las cadenas, H une dos nodos, H_msg resume
// el mensaje y la cuarta deriva claves y máscaras pseudoaleatorias

Node digest(SHA256_CTX& c) {
    Node out;
    SHA256_Final(out.data(), &c);
    return out;
}

SHA256_CTX start(std::uint64_t domain, const Node& key) {
    SHA256_CTX c;
    SHA256_Init(&c);
    auto pad = to_byte(domain);
    SHA256_Update(&c, pad.data(), pad.size());
    SHA256_Update(&c, key.data(), key.size());
    return c;
}

/**
 * @brief Función pseudoaleatoria con clave fija.
 *
 * El prefijo y la clave ocupan un bloque exacto de SHA-256, así que el estado tras ese
 * bloque se calcula una vez y se reutiliza en cada llamada.
 */
class Prf {
public:
    explicit Prf(const Node& key) : mid_(start(3, key)) {}

    Node operator()(const Adrs& adrs) const {
        SHA256_CTX c = mid_;
        auto b = adrs.bytes();
        SHA256_Update(&c, b.data(), b.size());
        return digest(c);
    }

    Node operator()(std::span<const std::uint8_t, 32> m) const {
        SHA256_CTX c = mid_;
        SHA256_Update(&c, m.data(), m.size());
        return digest(c);
    }

private:
    SHA256_CTX mid_;
};

Node xor_nodes(const Node& a, const Node& b) {
    Node out;
    for (int i = 0; i < N; ++i) out[i] = a[i] ^ b[i];
    return out;
}

Node F(const Node& key, const Node& m) {
    SHA256_CTX c = start(0, key);
    SHA256_Update(&c, m.data(), m.size());
    return digest(c);
}

/**
 * @brief Une dos nodos en uno con una clave y dos máscaras pseudoaleatorias.
 * @param left Nodo izquierdo.
 * @param right Nodo derecho.
 * @param prf Función pseudoaleatoria de la semilla pública.
 * @param adrs Dirección del nodo resultante.
 * @return El nodo padre.
 */
Node rand_hash(const Node& left, const Node& right, const Prf& prf, Adrs adrs) {
    adrs.key_and_mask(0);
    Node key = prf(adrs);
    adrs.key_and_mask(1);
    Node bm0 = prf(adrs);
    adrs.key_and_mask(2);
    Node bm1 = prf(adrs);

    SHA256_CTX c = start(1, key);
    Node l = xor_nodes(left, bm0), r = xor_nodes(right, bm1);
    SHA256_Update(&c, l.data(), N);
    SHA256_Update(&c, r.data(), N);
    return digest(c);
}

// ---------------------------------------------------------------- WOTS+

Node chain_steps(Node x, int start, int steps, const Prf& prf, Adrs adrs) {
    for (int j = start; j < start + steps; ++j) {
        adrs.hash(std::uint32_t(j));
        adrs.key_and_mask(0);
        Node key = prf(adrs);
        adrs.key_and_mask(1);
        Node mask = prf(adrs);
        x = F(key, xor_nodes(x, mask));
    }
    return x;
}

Adrs ots_adrs(std::uint32_t index) {
    Adrs a;
    a.type(kOts);
    a.ots(index);
    return a;
}

/**
 * @brief Deriva el valor secreto de una cadena WOTS+ a partir de la semilla privada.
 * @param sk_prf Función pseudoaleatoria de la semilla privada.
 * @param index Índice de la hoja.
 * @param chain Número de la cadena.
 * @return El valor secreto, primer eslabón de la cadena.
 */
Node wots_sk(const Prf& sk_prf, std::uint32_t index, int chain) {
    Adrs a = ots_adrs(index);
    a.chain(std::uint32_t(chain));
    return sk_prf(a);
}

/**
 * @brief Comprime las 67 claves públicas WOTS+ de una hoja en un solo nodo.
 * @param pk Claves públicas de las cadenas.
 * @param index Índice de la hoja.
 * @param prf Función pseudoaleatoria de la semilla pública.
 * @return El nodo hoja del árbol.
 */
Node ltree(std::array<Node, LEN> pk, std::uint32_t index, const Prf& prf) {
    Adrs adrs;
    adrs.type(kLtree);
    adrs.ltree(index);
    int len = LEN;
    std::uint32_t height = 0;
    while (len > 1) {
        adrs.height(height);
        for (int i = 0; i < len / 2; ++i) {
            adrs.index(std::uint32_t(i));
            pk[i] = rand_hash(pk[2 * i], pk[2 * i + 1], prf, adrs);
        }
        if (len % 2 == 1) pk[len / 2] = pk[len - 1];
        len = (len + 1) / 2;
        ++height;
    }
    return pk[0];
}

Node leaf(std::uint32_t index, const Prf& sk_prf, const Prf& prf) {
    std::array<Node, LEN> pk;
    Adrs adrs = ots_adrs(index);
    for (int i = 0; i < LEN; ++i) {
        adrs.chain(std::uint32_t(i));
        pk[i] = chain_steps(wots_sk(sk_prf, index, i), 0, W - 1, prf, adrs);
    }
    return ltree(pk, index, prf);
}

Node parent(const Node& left, const Node& right, int child_height, std::uint32_t parent_index, const Prf& prf) {
    Adrs adrs;
    adrs.type(kHashTree);
    adrs.height(std::uint32_t(child_height));
    adrs.index(parent_index);
    return rand_hash(left, right, prf, adrs);
}

/**
 * @brief Calcula dónde empieza un nivel dentro del vector de nodos del árbol.
 * @param h Altura del árbol.
 * @param level Nivel, con las hojas en el nivel 0.
 * @return La posición del primer nodo de ese nivel.
 */
std::size_t level_offset(int h, int level) {
    std::size_t off = 0;
    for (int l = 0; l < level; ++l) off += std::size_t(1) << (h - l);
    return off;
}

Node random_node() {
    Node n;
    if (RAND_bytes(n.data(), N) != 1) throw std::runtime_error("RAND_bytes falló");
    return n;
}

}  // namespace

// ---------------------------------------------------------------- Funciones públicas

PrivateKey keygen(int h) {
    if (h < 1 || h > 24) throw std::invalid_argument("altura fuera de rango (1..24)");

    PrivateKey key;
    key.h = h;
    key.sk_seed = random_node();
    key.sk_prf = random_node();
    key.pub_seed = random_node();

    Prf prf(key.pub_seed), sk_prf(key.sk_seed);
    key.tree.resize((std::size_t(2) << h) - 1);

    const std::uint32_t leaves = std::uint32_t(1) << h;
    for (std::uint32_t i = 0; i < leaves; ++i) key.tree[i] = leaf(i, sk_prf, prf);

    for (int level = 1; level <= h; ++level) {
        std::size_t below = level_offset(h, level - 1), here = level_offset(h, level);
        std::uint32_t count = std::uint32_t(1) << (h - level);
        for (std::uint32_t i = 0; i < count; ++i) {
            key.tree[here + i] = parent(key.tree[below + 2 * i], key.tree[below + 2 * i + 1], level - 1, i, prf);
        }
    }
    key.root = key.tree.back();
    return key;
}

Node hash_message(const Node& r, const Node& root, std::uint32_t index, std::span<const std::uint8_t> message) {
    SHA256_CTX c = start(2, r);
    SHA256_Update(&c, root.data(), N);
    auto idx = to_byte(index);
    SHA256_Update(&c, idx.data(), idx.size());
    SHA256_Update(&c, message.data(), message.size());
    return digest(c);
}

Digits digits(const Node& m) {
    Digits d{};
    int csum = 0;
    for (int i = 0; i < LEN1; ++i) {
        d[i] = (i % 2 == 0) ? (m[i / 2] >> 4) : (m[i / 2] & 0xF);
        csum += W - 1 - d[i];
    }
    // El checksum cabe en 12 bits, así que sus tres dígitos son sus tres grupos de 4 bits
    d[LEN1] = (csum >> 8) & 0xF;
    d[LEN1 + 1] = (csum >> 4) & 0xF;
    d[LEN1 + 2] = csum & 0xF;
    return d;
}

Node chain(const PublicKey& pk, std::uint32_t index, int chain_index, Node x, int start, int steps) {
    Adrs adrs = ots_adrs(index);
    adrs.chain(std::uint32_t(chain_index));
    return chain_steps(x, start, steps, Prf(pk.pub_seed), adrs);
}

Signature sign_at(const PrivateKey& key, std::uint32_t index, std::span<const std::uint8_t> message) {
    if (index >= key.capacity()) throw std::out_of_range("índice fuera del árbol");

    Prf prf(key.pub_seed), sk_prf(key.sk_seed), msg_prf(key.sk_prf);
    Signature sig;
    sig.index = index;
    sig.r = msg_prf(to_byte(index));

    Digits d = digits(hash_message(sig.r, key.root, index, message));
    Adrs adrs = ots_adrs(index);
    for (int i = 0; i < LEN; ++i) {
        adrs.chain(std::uint32_t(i));
        sig.wots[i] = chain_steps(wots_sk(sk_prf, index, i), 0, d[i], prf, adrs);
    }

    sig.auth.resize(key.h);
    for (int level = 0; level < key.h; ++level) {
        std::uint32_t sibling = (index >> level) ^ 1;
        sig.auth[level] = key.tree[level_offset(key.h, level) + sibling];
    }
    return sig;
}

Signature sign(PrivateKey& key, std::span<const std::uint8_t> message) {
    if (key.remaining() == 0) throw std::runtime_error("clave XMSS agotada: no quedan hojas");
    Signature sig = sign_at(key, key.next_index, message);
    ++key.next_index;
    return sig;
}

bool verify(const PublicKey& pk, std::span<const std::uint8_t> message, const Signature& sig) {
    if (sig.index >= (std::uint64_t(1) << pk.h) || int(sig.auth.size()) != pk.h) return false;

    Prf prf(pk.pub_seed);
    Digits d = digits(hash_message(sig.r, pk.root, sig.index, message));

    std::array<Node, LEN> wots_pk;
    Adrs adrs = ots_adrs(sig.index);
    for (int i = 0; i < LEN; ++i) {
        adrs.chain(std::uint32_t(i));
        wots_pk[i] = chain_steps(sig.wots[i], d[i], W - 1 - d[i], prf, adrs);
    }

    Node node = ltree(wots_pk, sig.index, prf);
    for (int k = 0; k < pk.h; ++k) {
        std::uint32_t parent_index = sig.index >> (k + 1);
        if (((sig.index >> k) & 1) == 0) node = parent(node, sig.auth[k], k, parent_index, prf);
        else node = parent(sig.auth[k], node, k, parent_index, prf);
    }
    return node == pk.root;
}

}  // namespace xmss
