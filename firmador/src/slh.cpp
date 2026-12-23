#include "slh.hpp"

#include <openssl/core_names.h>
#include <openssl/err.h>
#include <openssl/params.h>
#include <openssl/pem.h>

#include <stdexcept>

namespace fs = std::filesystem;

namespace {

using Bio = std::unique_ptr<BIO, Deleter<BIO_free>>;
using PKeyCtx = std::unique_ptr<EVP_PKEY_CTX, Deleter<EVP_PKEY_CTX_free>>;
using MdCtx = std::unique_ptr<EVP_MD_CTX, Deleter<EVP_MD_CTX_free>>;

[[noreturn]] void fail(std::string message) {
    if (unsigned long err = ERR_get_error()) {
        char detail[256];
        ERR_error_string_n(err, detail, sizeof detail);
        message += ": ";
        message += detail;
    }
    ERR_clear_error();
    throw std::runtime_error(message);
}

Bio open_file(const fs::path& path, const char* mode) {
    Bio bio(BIO_new_file(path.string().c_str(), mode));
    if (!bio) fail("no se pudo abrir " + path.string());
    return bio;
}

/**
 * @brief Arma los parámetros de firma o de verificación para OpenSSL.
 * @param deterministic Indicador de firma determinista, o nulo al verificar.
 * @param context Cadena de contexto, vacía si no se usa.
 * @return Los parámetros. Los punteros deben seguir válidos mientras se usen.
 */
std::vector<OSSL_PARAM> signature_params(int* deterministic, const std::string& context) {
    std::vector<OSSL_PARAM> params;
    if (deterministic) {
        params.push_back(OSSL_PARAM_construct_int(OSSL_SIGNATURE_PARAM_DETERMINISTIC, deterministic));
    }
    if (!context.empty()) {
        params.push_back(OSSL_PARAM_construct_octet_string(
            OSSL_SIGNATURE_PARAM_CONTEXT_STRING, const_cast<char*>(context.data()), context.size()));
    }
    params.push_back(OSSL_PARAM_construct_end());
    return params;
}

}  // namespace

PKey generate_key(const std::string& algorithm) {
    PKeyCtx ctx(EVP_PKEY_CTX_new_from_name(nullptr, algorithm.c_str(), nullptr));
    if (!ctx) fail("algoritmo desconocido: " + algorithm);

    EVP_PKEY* key = nullptr;
    if (EVP_PKEY_keygen_init(ctx.get()) != 1 || EVP_PKEY_generate(ctx.get(), &key) != 1) {
        fail("no se pudo generar la clave");
    }
    return PKey(key);
}

std::string algorithm_name(const EVP_PKEY* key) {
    return EVP_PKEY_get0_type_name(key);
}

void save_private_key(const EVP_PKEY* key, const fs::path& path) {
    Bio bio = open_file(path, "w");
    if (PEM_write_bio_PrivateKey(bio.get(), key, nullptr, nullptr, 0, nullptr, nullptr) != 1) {
        fail("no se pudo escribir " + path.string());
    }
}

void save_public_key(const EVP_PKEY* key, const fs::path& path) {
    Bio bio = open_file(path, "w");
    if (PEM_write_bio_PUBKEY(bio.get(), key) != 1) fail("no se pudo escribir " + path.string());
}

PKey load_private_key(const fs::path& path) {
    Bio bio = open_file(path, "r");
    PKey key(PEM_read_bio_PrivateKey(bio.get(), nullptr, nullptr, nullptr));
    if (!key) fail("no se pudo leer la clave privada de " + path.string());
    return key;
}

PKey load_public_key(const fs::path& path) {
    Bio bio = open_file(path, "r");
    PKey key(PEM_read_bio_PUBKEY(bio.get(), nullptr, nullptr, nullptr));
    if (!key) fail("no se pudo leer la clave pública de " + path.string());
    return key;
}

Bytes sign(EVP_PKEY* key, std::span<const unsigned char> message, const SignOptions& options) {
    int deterministic = options.deterministic ? 1 : 0;
    std::vector<OSSL_PARAM> params = signature_params(&deterministic, options.context);

    MdCtx ctx(EVP_MD_CTX_new());
    if (!ctx || EVP_DigestSignInit_ex(ctx.get(), nullptr, nullptr, nullptr, nullptr, key, params.data()) != 1) {
        fail("no se pudo iniciar la firma");
    }

    size_t size = 0;
    if (EVP_DigestSign(ctx.get(), nullptr, &size, message.data(), message.size()) != 1) {
        fail("no se pudo calcular el tamaño de la firma");
    }
    Bytes signature(size);
    if (EVP_DigestSign(ctx.get(), signature.data(), &size, message.data(), message.size()) != 1) {
        fail("no se pudo firmar");
    }
    signature.resize(size);
    return signature;
}

bool verify(EVP_PKEY* key, std::span<const unsigned char> message,
            std::span<const unsigned char> signature, const std::string& context) {
    std::vector<OSSL_PARAM> params = signature_params(nullptr, context);

    MdCtx ctx(EVP_MD_CTX_new());
    if (!ctx || EVP_DigestVerifyInit_ex(ctx.get(), nullptr, nullptr, nullptr, nullptr, key, params.data()) != 1) {
        fail("no se pudo iniciar la verificación");
    }

    bool valid = EVP_DigestVerify(ctx.get(), signature.data(), signature.size(),
                                  message.data(), message.size()) == 1;
    ERR_clear_error();
    return valid;
}
