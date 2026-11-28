#pragma once

#include <openssl/evp.h>

#include <filesystem>
#include <memory>
#include <span>
#include <string>
#include <vector>

using Bytes = std::vector<unsigned char>;

template <auto Free>
struct Deleter {
    template <class T>
    void operator()(T* p) const { Free(p); }
};

using PKey = std::unique_ptr<EVP_PKEY, Deleter<EVP_PKEY_free>>;

struct SignOptions {
    bool deterministic = false;
    std::string context;
};

PKey generate_key(const std::string& algorithm);
std::string algorithm_name(const EVP_PKEY* key);

void save_private_key(const EVP_PKEY* key, const std::filesystem::path& path);
void save_public_key(const EVP_PKEY* key, const std::filesystem::path& path);
PKey load_private_key(const std::filesystem::path& path);
PKey load_public_key(const std::filesystem::path& path);

Bytes sign(EVP_PKEY* key, std::span<const unsigned char> message, const SignOptions& options);
bool verify(EVP_PKEY* key, std::span<const unsigned char> message,
            std::span<const unsigned char> signature, const std::string& context);
