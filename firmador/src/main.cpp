#include "params.hpp"
#include "slh.hpp"

#include <algorithm>
#include <cctype>
#include <chrono>
#include <format>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <iterator>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

#ifdef _WIN32
#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#endif

namespace fs = std::filesystem;

namespace {

constexpr std::string_view kUsage = R"(comandos:
  keygen  <privada.pem> <publica.pem> [--alg SHA2-128s]
  sign    <privada.pem> <archivo> <firma> [--deterministic] [--context TEXTO]
  verify  <publica.pem> <archivo> <firma> [--context TEXTO]
  inspect <firma>
)";

struct Args {
    std::string command;
    std::vector<std::string> positional;
    std::string algorithm = "SLH-DSA-SHA2-128s";
    SignOptions options;
};

std::string upper(std::string s) {
    std::ranges::transform(s, s.begin(), [](unsigned char c) { return char(std::toupper(c)); });
    return s;
}

// Acepta "SLH-DSA-SHA2-128s" o la forma corta "sha2-128s".
std::string algorithm_from(const std::string& name) {
    std::string full = upper(name);
    return full.starts_with("SLH-DSA-") ? full : "SLH-DSA-" + full;
}

// Separa la línea en palabras. Las comillas agrupan: --context "app de pagos".
std::vector<std::string> split(const std::string& line) {
    std::istringstream in(line);
    std::vector<std::string> words;
    for (std::string word; in >> std::quoted(word);) words.push_back(std::move(word));
    return words;
}

Args parse_args(const std::vector<std::string>& words) {
    Args args;
    args.command = words[0];
    for (std::size_t i = 1; i < words.size(); ++i) {
        const std::string& arg = words[i];
        auto value = [&] {
            if (i + 1 >= words.size()) throw std::invalid_argument(std::format("{} necesita un valor", arg));
            return words[++i];
        };

        if (arg == "--deterministic") args.options.deterministic = true;
        else if (arg == "--context") args.options.context = value();
        else if (arg == "--alg") args.algorithm = algorithm_from(value());
        else if (arg.starts_with("--")) throw std::invalid_argument(std::format("opción desconocida: {}", arg));
        else args.positional.push_back(arg);
    }
    return args;
}

void expect_positional(const Args& args, std::size_t count) {
    if (args.positional.size() != count) {
        throw std::invalid_argument(std::format("{} espera {} argumentos", args.command, count));
    }
}

Bytes read_file(const fs::path& path) {
    std::ifstream in(path, std::ios::binary);
    if (!in) throw std::runtime_error("no se pudo leer " + path.string());
    return Bytes(std::istreambuf_iterator<char>(in), {});
}

void write_file(const fs::path& path, const Bytes& data) {
    std::ofstream out(path, std::ios::binary);
    out.write(reinterpret_cast<const char*>(data.data()), std::streamsize(data.size()));
    if (!out) throw std::runtime_error("no se pudo escribir " + path.string());
}

template <class F>
double time_ms(F&& f) {
    auto start = std::chrono::steady_clock::now();
    f();
    return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count();
}

std::string hex(std::span<const unsigned char> bytes, std::size_t max_bytes) {
    std::string out;
    for (std::size_t i = 0; i < std::min(bytes.size(), max_bytes); ++i) {
        out += std::format("{:02x}", bytes[i]);
    }
    if (bytes.size() > max_bytes) out += "…";
    return out;
}

void cmd_keygen(const Args& args) {
    expect_positional(args, 2);

    PKey key;
    double ms = time_ms([&] { key = generate_key(args.algorithm); });
    save_private_key(key.get(), args.positional[0]);
    save_public_key(key.get(), args.positional[1]);

    std::cout << std::format("{}: par de claves generado en {:.1f} ms\n", algorithm_name(key.get()), ms);
}

void cmd_sign(const Args& args) {
    expect_positional(args, 3);

    PKey key = load_private_key(args.positional[0]);
    Bytes message = read_file(args.positional[1]);
    Bytes signature;
    double ms = time_ms([&] { signature = sign(key.get(), message, args.options); });
    write_file(args.positional[2], signature);

    std::cout << std::format("{}: firma de {} B en {:.1f} ms ({})\n", algorithm_name(key.get()),
                             signature.size(), ms, args.options.deterministic ? "determinista" : "hedged");
}

void cmd_verify(const Args& args) {
    expect_positional(args, 3);

    PKey key = load_public_key(args.positional[0]);
    Bytes message = read_file(args.positional[1]);
    Bytes signature = read_file(args.positional[2]);
    bool valid = false;
    double ms = time_ms([&] { valid = verify(key.get(), message, signature, args.options.context); });

    std::cout << std::format("{}: firma {} ({:.1f} ms)\n", algorithm_name(key.get()),
                             valid ? "VÁLIDA" : "INVÁLIDA", ms);
}

void cmd_inspect(const Args& args) {
    expect_positional(args, 1);

    Bytes sig = read_file(args.positional[0]);
    std::optional<ParamSet> found = param_set_for_signature(sig.size());
    if (!found) {
        throw std::runtime_error(std::format("{} B no corresponde a ningún conjunto de SLH-DSA", sig.size()));
    }
    const ParamSet& p = *found;

    std::cout << std::format("{} B -> SLH-DSA-*-{}   n={} h={} d={} h'={} a={} k={} len={}\n\n",
                             sig.size(), p.name, p.n, p.h, p.d, p.hp, p.a, p.k, p.wots_len());

    auto row = [&](std::string_view label, std::size_t from, std::size_t size, std::string_view note) {
        std::span<const unsigned char> part(sig.data() + from, size);
        std::cout << std::format("  {:<10}{:>7}{:>7}{:>7}   {:<14}{}\n",
                                 label, from, from + size, size, hex(part, 6), note);
    };

    const std::size_t fors_from = p.r_size();
    const std::size_t ht_from = fors_from + p.fors_size();

    std::cout << std::format("  {:<10}{:>7}{:>7}{:>7}   {}\n", "tramo", "desde", "hasta", "bytes", "inicio");
    row("R", 0, p.r_size(), "");
    row("SIG_FORS", fors_from, p.fors_size(), std::format("{} árboles × (1 hoja + {} nodos) × {} B", p.k, p.a, p.n));
    row("SIG_HT", ht_from, p.ht_size(), std::format("{} capas XMSS", p.d));
    for (int layer = 0; layer < p.d; ++layer) {
        row(std::format("  capa {}", layer), ht_from + layer * p.xmss_size(), p.xmss_size(),
            std::format("WOTS+ {} B + camino {} B", p.wots_len() * p.n, p.hp * p.n));
    }

    std::cout << std::format("\n  R = {}\n", hex(std::span(sig).first(p.r_size()), p.r_size()));
}

void run(const Args& args) {
    if (args.command == "keygen") cmd_keygen(args);
    else if (args.command == "sign") cmd_sign(args);
    else if (args.command == "verify") cmd_verify(args);
    else if (args.command == "inspect") cmd_inspect(args);
    else throw std::invalid_argument("comando desconocido: " + args.command);
}

}  // namespace

// Lee comandos hasta el fin de la entrada (Ctrl+Z y Enter en Windows, Ctrl+D en Unix).
int main() {
#ifdef _WIN32
    SetConsoleOutputCP(CP_UTF8);
#endif
    std::string line;
    while (std::cout << "firmador> " << std::flush && std::getline(std::cin, line)) {
        std::vector<std::string> words = split(line);
        if (words.empty()) continue;
        try {
            run(parse_args(words));
        } catch (const std::invalid_argument& e) {
            std::cerr << "error: " << e.what() << "\n\n" << kUsage;
        } catch (const std::exception& e) {
            std::cerr << "error: " << e.what() << '\n';
        }
    }
    std::cout << '\n';
}
