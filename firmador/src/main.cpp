// Experimento: ¿sirve una firma con estado (XMSS) para la firma digital ciudadana?
//
// Tres pruebas, cada una escribe un CSV en la carpeta de resultados:
//   costos  tiempo de keygen/firma/verificación y tamaños, XMSS por altura vs SLH-DSA
//   reuso   qué pasa si un índice XMSS se usa dos o más veces (copia de seguridad,
//           clon del dispositivo): probabilidad de falsificar y falsificación real
//   estado  cuánto cuesta guardar el índice en disco de forma segura antes de firmar
//
// La cuarta prueba (agotamiento de hojas a escala de país) es una simulación
// que no necesita criptografía y está en scripts/agotamiento.py.

#include "params.hpp"
#include "slh.hpp"
#include "xmss.hpp"

#include <openssl/rand.h>

#include <algorithm>
#include <atomic>
#include <mutex>
#include <thread>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <filesystem>
#include <format>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

#ifdef _WIN32
#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <io.h>
#include <windows.h>
#else
#include <unistd.h>
#endif

namespace fs = std::filesystem;
using Clock = std::chrono::steady_clock;

namespace {

constexpr std::string_view kUsage = R"(uso: firmador <prueba> [opciones]

pruebas:
  costos   keygen, firma, verificación y tamaños: XMSS por altura vs SLH-DSA
  reuso    reutilización de índice en XMSS y falsificación de una firma
  estado   costo de guardar el índice en disco antes de cada firma
  todo     las tres anteriores

opciones:
  --out DIR          carpeta de resultados (por defecto: resultados)
  --hmin N --hmax N  alturas de XMSS para 'costos' (por defecto 8 y 16)
  --presupuesto N    intentos máximos para falsificar en el escenario, en log2 (por defecto 34)
  --firmas N         firmas por modo en 'estado' (por defecto 1000)
)";

struct Options {
    std::string test;
    fs::path out = "resultados";
    int hmin = 8, hmax = 16;
    int budget_log2 = 34;
    int signatures = 1000;
};

Options parse(int argc, char** argv) {
    if (argc < 2) throw std::invalid_argument("falta la prueba");
    Options o;
    o.test = argv[1];
    for (int i = 2; i < argc; ++i) {
        std::string a = argv[i];
        auto value = [&] {
            if (i + 1 >= argc) throw std::invalid_argument(a + " necesita un valor");
            return std::string(argv[++i]);
        };
        if (a == "--out") o.out = value();
        else if (a == "--hmin") o.hmin = std::stoi(value());
        else if (a == "--hmax") o.hmax = std::stoi(value());
        else if (a == "--presupuesto") o.budget_log2 = std::stoi(value());
        else if (a == "--firmas") o.signatures = std::stoi(value());
        else throw std::invalid_argument("opción desconocida: " + a);
    }
    return o;
}

template <class F>
double time_ms(F&& f) {
    auto start = Clock::now();
    f();
    return std::chrono::duration<double, std::milli>(Clock::now() - start).count();
}

Bytes random_bytes(std::size_t n) {
    Bytes b(n);
    if (RAND_bytes(b.data(), int(n)) != 1) throw std::runtime_error("RAND_bytes falló");
    return b;
}

Bytes text(std::string_view s) { return Bytes(s.begin(), s.end()); }

std::ofstream open_csv(const fs::path& path, std::string_view header) {
    fs::create_directories(path.parent_path());
    std::ofstream out(path);
    if (!out) throw std::runtime_error("no se pudo crear " + path.string());
    out << header << '\n';
    return out;
}

// ============================================================ prueba 1: costos

void test_costs(const Options& o) {
    std::cout << "== Prueba 1: costos de XMSS (por altura) frente a SLH-DSA ==\n\n";
    auto csv = open_csv(o.out / "costos.csv",
                        "esquema,parametro,h,firmas_max_log2,keygen_ms,firma_ms,verif_ms,firma_B,pk_B");
    std::cout << std::format("{:<10}{:<12}{:>14}{:>11}{:>11}{:>10}\n",
                             "esquema", "parámetro", "keygen (ms)", "firma", "verif.", "firma B");

    const Bytes message = random_bytes(256);

    for (int h = o.hmin; h <= o.hmax; h += 2) {
        xmss::PrivateKey key;
        double keygen = time_ms([&] { key = xmss::keygen(h); });

        const int reps = 50;
        std::vector<xmss::Signature> sigs;
        double sign = time_ms([&] { for (int i = 0; i < reps; ++i) sigs.push_back(xmss::sign(key, message)); }) / reps;
        bool ok = true;
        double verify = time_ms([&] { for (auto& s : sigs) ok &= xmss::verify(key.public_key(), message, s); }) / reps;
        if (!ok) throw std::runtime_error("una firma XMSS no verificó");

        csv << std::format("XMSS,h={},{},{},{:.3f},{:.3f},{:.3f},{},{}\n", h, h, h, keygen, sign, verify,
                           xmss::signature_size(h), xmss::public_key_size());
        std::cout << std::format("{:<10}{:<12}{:>14.1f}{:>11.3f}{:>11.3f}{:>10}\n", "XMSS",
                                 std::format("h={}", h), keygen, sign, verify, xmss::signature_size(h));
    }

    for (const ParamSet& p : kParamSets) {
        std::string alg = std::format("SLH-DSA-SHA2-{}", p.name);
        const int reps = p.name.ends_with('s') ? 3 : 10;
        PKey key;
        double keygen = time_ms([&] { for (int i = 0; i < reps; ++i) key = generate_key(alg); }) / reps;
        std::vector<Bytes> sigs;
        double sign_t = time_ms([&] { for (int i = 0; i < reps; ++i) sigs.push_back(sign(key.get(), message, {})); }) / reps;
        bool ok = true;
        double verify_t = time_ms([&] { for (auto& s : sigs) ok &= verify(key.get(), message, s, ""); }) / reps;
        if (!ok) throw std::runtime_error("una firma SLH-DSA no verificó");

        csv << std::format("SLH-DSA,SHA2-{},{},64,{:.3f},{:.3f},{:.3f},{},{}\n", p.name, p.h, keygen, sign_t,
                           verify_t, p.signature_size(), 2 * p.n);
        std::cout << std::format("{:<10}{:<12}{:>14.1f}{:>11.3f}{:>11.3f}{:>10}\n", "SLH-DSA",
                                 std::format("SHA2-{}", p.name), keygen, sign_t, verify_t, p.signature_size());
    }
    std::cout << '\n';
}

// ============================================================ prueba 2: reuso

// Posición mínima conocida de cada cadena WOTS+ tras ver varias firmas con la misma hoja.
xmss::Digits min_digits(const std::vector<xmss::Digits>& seen) {
    xmss::Digits m = seen.front();
    for (const auto& d : seen) {
        for (int i = 0; i < xmss::LEN; ++i) m[i] = std::min(m[i], d[i]);
    }
    return m;
}

// Probabilidad exacta de que un hash de mensaje al azar sea falsificable: todos sus
// dígitos (incluido el checksum) deben ser >= a lo que el atacante ya conoce.
double forge_probability(const xmss::Digits& m) {
    // dist[c] = P(checksum = c y todos los dígitos del mensaje >= m_i)
    std::vector<double> dist(1, 1.0);
    for (int i = 0; i < xmss::LEN1; ++i) {
        std::vector<double> next(dist.size() + xmss::W - 1, 0.0);
        for (std::size_t c = 0; c < dist.size(); ++c) {
            if (dist[c] == 0) continue;
            for (int v = m[i]; v < xmss::W; ++v) next[c + (xmss::W - 1 - v)] += dist[c] / xmss::W;
        }
        dist = std::move(next);
    }
    double p = 0;
    for (std::size_t c = 0; c < dist.size(); ++c) {
        int c0 = int(c >> 8) & 0xF, c1 = int(c >> 4) & 0xF, c2 = int(c) & 0xF;
        if (c0 >= m[64] && c1 >= m[65] && c2 >= m[66]) p += dist[c];
    }
    return p;
}

struct ForgeResult {
    bool found = false;
    std::uint64_t attempts = 0;
    double ms = 0;
    bool verifies = false;
};

// El atacante solo ve firmas públicas: el índice, r, los valores WOTS+ y el camino.
// Elige r a su gusto hasta que el hash de SU mensaje caiga en dígitos que puede
// alcanzar avanzando las cadenas que ya conoce.
ForgeResult forge(const xmss::PublicKey& pk, const std::vector<xmss::Signature>& seen,
                  const std::vector<xmss::Digits>& seen_digits, const Bytes& fake, std::uint64_t budget) {
    ForgeResult res;
    const xmss::Digits m = min_digits(seen_digits);
    const std::uint32_t idx = seen.front().index;

    // Para cada cadena, un valor conocido en la posición mínima.
    std::array<xmss::Node, xmss::LEN> known;
    for (int i = 0; i < xmss::LEN; ++i) {
        for (std::size_t j = 0; j < seen.size(); ++j) {
            if (seen_digits[j][i] == m[i]) { known[i] = seen[j].wots[i]; break; }
        }
    }

    // Búsqueda en paralelo: cada hilo prueba valores de r distintos.
    const unsigned threads = std::max(1u, std::thread::hardware_concurrency());
    std::atomic<bool> done{false};
    std::atomic<std::uint64_t> tried{0};
    xmss::Node r{};
    xmss::Digits d{};
    std::mutex found_mutex;

    auto start = Clock::now();
    auto worker = [&](unsigned id) {
        xmss::Node rr{};
        rr[31] = std::uint8_t(id);
        std::uint64_t local = 0;
        for (std::uint64_t t = id; t < budget && !done.load(std::memory_order_relaxed); t += threads) {
            for (int b = 0; b < 8; ++b) rr[b] = std::uint8_t(t >> (8 * b));
            xmss::Digits dd = xmss::digits(xmss::hash_message(rr, pk.root, idx, fake));
            ++local;
            bool ok = true;
            for (int i = 0; i < xmss::LEN && ok; ++i) ok = dd[i] >= m[i];
            if (ok) {
                std::lock_guard lock(found_mutex);
                if (!done.exchange(true)) { r = rr; d = dd; }
                break;
            }
        }
        tried += local;
    };
    std::vector<std::thread> pool;
    for (unsigned i = 0; i < threads; ++i) pool.emplace_back(worker, i);
    for (auto& t : pool) t.join();
    res.found = done.load();
    res.attempts = tried.load();
    if (res.found) {
        xmss::Signature forged;
        forged.index = idx;
        forged.r = r;
        forged.auth = seen.front().auth;
        for (int i = 0; i < xmss::LEN; ++i) forged.wots[i] = xmss::chain(pk, idx, i, known[i], m[i], d[i] - m[i]);
        res.verifies = xmss::verify(pk, fake, forged);
    }
    res.ms = std::chrono::duration<double, std::milli>(Clock::now() - start).count();
    return res;
}

void test_reuse(const Options& o) {
    std::cout << "== Prueba 2: reutilización de índice en XMSS ==\n\n";

    // --- Escenario: se restaura una copia de seguridad del dispositivo de firma.
    xmss::PrivateKey device = xmss::keygen(10);
    const xmss::PublicKey pk = device.public_key();
    std::vector<xmss::Signature> published;
    std::vector<Bytes> documents;

    xmss::PrivateKey backup;
    for (int i = 0; i < 100; ++i) {
        if (i == 60) backup = device;  // copia de seguridad nocturna
        documents.push_back(text(std::format("documento original {}", i)));
        published.push_back(xmss::sign(device, documents.back()));
    }
    // Falla el disco; se restaura la copia y se siguen firmando documentos nuevos.
    device = backup;
    for (int i = 0; i < 40; ++i) {
        documents.push_back(text(std::format("documento tras restaurar {}", i)));
        published.push_back(xmss::sign(device, documents.back()));
    }
    std::vector<int> uses(device.capacity(), 0);
    for (auto& s : published) ++uses[s.index];
    int reused = int(std::count_if(uses.begin(), uses.end(), [](int u) { return u > 1; }));
    bool all_valid = true;
    for (std::size_t i = 0; i < published.size(); ++i) all_valid &= xmss::verify(pk, documents[i], published[i]);
    std::cout << std::format(
        "Escenario copia de seguridad: 100 firmas, se restaura la copia del índice 60 y se firman 40 más.\n"
        "  Todas las firmas verifican: {}. Índices usados dos veces: {} (del 60 al 99).\n"
        "  Nadie lo nota: el verificador no puede saber que el índice se repitió.\n\n",
        all_valid ? "sí" : "no", reused);

    // El atacante ve las 140 firmas publicadas y escoge el índice repetido más débil.
    const Bytes fake = text("Yo, el titular de esta clave, cedo la propiedad de mi casa a M. Mallory.");
    const std::uint64_t budget = std::uint64_t(1) << o.budget_log2;
    double best_cost = 1e9;
    std::uint32_t best_idx = 0;
    for (std::uint32_t idx = 0; idx < device.capacity(); ++idx) {
        if (uses[idx] < 2) continue;
        std::vector<xmss::Digits> ds;
        for (std::size_t i = 0; i < published.size(); ++i) {
            if (published[i].index == idx) ds.push_back(xmss::digits(xmss::hash_message(published[i].r, pk.root, idx, documents[i])));
        }
        double cost = -std::log2(forge_probability(min_digits(ds)));
        if (cost < best_cost) { best_cost = cost; best_idx = idx; }
    }
    std::cout << std::format("  El índice repetido más débil es el {}: falsificar cuesta unos 2^{:.1f} hashes.\n",
                             best_idx, best_cost);
    auto csv_esc = open_csv(o.out / "reuso_escenario.csv", "indices_repetidos,indice_mas_debil,log2_intentos,falsificada,intentos_reales,segundos,hilos");
    bool forged_ok = false;
    ForgeResult f;
    if (best_cost <= o.budget_log2 - 1) {
        std::cout << "  Buscando la falsificación (usa todos los núcleos; puede tardar minutos)...\n" << std::flush;
        std::vector<xmss::Signature> sigs;
        std::vector<xmss::Digits> ds;
        for (std::size_t i = 0; i < published.size(); ++i) {
            if (published[i].index != best_idx) continue;
            sigs.push_back(published[i]);
            ds.push_back(xmss::digits(xmss::hash_message(published[i].r, pk.root, best_idx, documents[i])));
        }
        f = forge(pk, sigs, ds, fake, budget);
        forged_ok = f.found && f.verifies;
        std::cout << std::format("  Falsificación: {} tras {} intentos ({:.1f} s).\n",
                                 forged_ok ? "firma falsa ACEPTADA por el verificador" : "no encontrada",
                                 f.attempts, f.ms / 1000);
    } else {
        std::cout << std::format("  Supera el presupuesto de 2^{} de esta prueba; un atacante con GPU sí puede pagarlo.\n",
                                 o.budget_log2);
    }
    csv_esc << std::format("{},{},{:.2f},{},{},{:.1f},{}\n", reused, best_idx, best_cost, forged_ok ? 1 : 0,
                           f.attempts, f.ms / 1000, std::max(1u, std::thread::hardware_concurrency()));
    std::cout << '\n';

    // --- Probabilidad de falsificar según cuántas veces se repitió el índice.
    const int trials = 200;
    auto csv = open_csv(o.out / "reuso.csv",
                        "repeticiones,pruebas,log2_intentos_mediana,log2_intentos_p10,log2_intentos_p90,"
                        "falsif_intentadas,falsif_logradas,falsif_verificadas,intentos_reales_mediana,ms_mediana");
    std::cout << "Se intenta una falsificación real en las pruebas cuyo costo esperado es <= 2^26 hashes.\n";
    std::cout << std::format("{:>6}{:>16}{:>12}{:>12}{:>16}\n", "firmas", "log2(1/p) med.", "p10", "p90",
                             "falsificadas");

    xmss::PrivateKey key = xmss::keygen(4);  // basta un árbol pequeño: solo importa una hoja
    for (int q = 1; q <= 8; ++q) {
        std::vector<double> costs;
        std::vector<ForgeResult> forged;
        for (int t = 0; t < trials; ++t) {
            std::uint32_t idx = std::uint32_t(t % key.capacity());
            std::vector<xmss::Signature> sigs;
            std::vector<xmss::Digits> ds;
            for (int j = 0; j < q; ++j) {
                Bytes msg = random_bytes(64);
                sigs.push_back(xmss::sign_at(key, idx, msg));
                ds.push_back(xmss::digits(xmss::hash_message(sigs.back().r, key.root, idx, msg)));
            }
            double p = forge_probability(min_digits(ds));
            double cost = p > 0 ? -std::log2(p) : 1e9;
            costs.push_back(cost);
            // Falsificación real en las primeras pruebas cuyo costo esperado cabe en el presupuesto.
            if (forged.size() < 5 && cost <= 26) {
                forged.push_back(forge(key.public_key(), sigs, ds, fake, budget));
            }
        }
        std::sort(costs.begin(), costs.end());
        auto pct = [&](double f) { return costs[std::size_t(f * (costs.size() - 1))]; };
        int found = 0, verified = 0;
        std::vector<double> attempts, ms;
        for (auto& f : forged) {
            if (!f.found) continue;
            ++found;
            verified += f.verifies;
            attempts.push_back(double(f.attempts));
            ms.push_back(f.ms);
        }
        std::sort(attempts.begin(), attempts.end());
        std::sort(ms.begin(), ms.end());
        double med_att = attempts.empty() ? 0 : attempts[attempts.size() / 2];
        double med_ms = ms.empty() ? 0 : ms[ms.size() / 2];

        csv << std::format("{},{},{:.2f},{:.2f},{:.2f},{},{},{},{:.0f},{:.1f}\n", q, trials, pct(0.5), pct(0.1),
                           pct(0.9), forged.size(), found, verified, med_att, med_ms);
        std::cout << std::format("{:>6}{:>16.1f}{:>12.1f}{:>12.1f}{:>11}/{}{}\n", q, pct(0.5), pct(0.1), pct(0.9),
                                 verified, forged.size(),
                                 found ? std::format("  (~{:.0f} intentos, {:.0f} ms)", med_att, med_ms) : "");
    }
    std::cout << "\n  log2(1/p): hashes que necesita el atacante, en log2. Con 1 firma es inalcanzable;\n"
                 "  'falsificadas' cuenta firmas falsas que el verificador XMSS aceptó como válidas.\n\n";

    // --- Lo mismo con SLH-DSA: restaurar una copia no tiene ningún efecto.
    // La "copia restaurada" es la misma clave privada: no hay nada más que restaurar.
    PKey slh = generate_key("SLH-DSA-SHA2-128f");
    int ok = 0;
    for (int i = 0; i < 40; ++i) {
        Bytes msg = text(std::format("documento tras restaurar {}", i));
        ok += verify(slh.get(), msg, sign(slh.get(), msg, {}), "");
    }
    std::cout << std::format("SLH-DSA con la copia restaurada: {}/40 firmas válidas y nada que reutilizar:\n"
                             "  la hoja la elige el hash del mensaje, no un contador.\n\n", ok);
}

// ============================================================ prueba 3: estado

void sync_to_disk(std::FILE* f) {
    std::fflush(f);
#ifdef _WIN32
    _commit(_fileno(f));
#else
    fsync(fileno(f));
#endif
}

void test_state(const Options& o) {
    std::cout << "== Prueba 3: costo de guardar el estado ==\n\n";
    const int h = 12;
    const int n = std::min<int>(o.signatures, (1 << h) / 3);
    const Bytes message = random_bytes(256);
    xmss::PrivateKey key = xmss::keygen(h);

    fs::create_directories(o.out);
    const fs::path state_file = o.out / "estado_xmss.bin";

    // modo 0: índice solo en memoria (inseguro: un corte de luz lo pierde)
    // modo 1: se escribe a archivo antes de entregar la firma (sin fsync)
    // modo 2: se escribe y se fuerza a disco con fsync (lo que exige un HSM serio)
    auto run = [&](int mode) {
        std::FILE* f = mode ? std::fopen(state_file.string().c_str(), "wb") : nullptr;
        double ms = time_ms([&] {
            for (int i = 0; i < n; ++i) {
                std::uint32_t idx = key.next_index;
                if (f) {
                    // Primero se reserva el índice en disco y DESPUÉS se firma.
                    std::uint32_t next = idx + 1;
                    std::fseek(f, 0, SEEK_SET);
                    std::fwrite(&next, sizeof next, 1, f);
                    if (mode == 2) sync_to_disk(f);
                    else std::fflush(f);
                }
                xmss::sign(key, message);
            }
        });
        if (f) std::fclose(f);
        return ms / n;
    };

    auto csv = open_csv(o.out / "estado.csv", "modo,firmas,ms_por_firma,firmas_por_s");
    auto report = [&](std::string_view mode, double ms) {
        csv << std::format("\"{}\",{},{:.4f},{:.1f}\n", mode, n, ms, 1000.0 / ms);
        std::cout << std::format("  {:<36}{:>10.3f} ms/firma {:>10.0f} firmas/s\n", mode, ms, 1000.0 / ms);
    };
    report("XMSS h=12, estado solo en memoria", run(0));
    report("XMSS h=12, estado en archivo", run(1));
    report("XMSS h=12, estado en archivo + fsync", run(2));
    fs::remove(state_file);

    // Varios hilos (o varios servidores) comparten la misma clave. Si leer y avanzar el
    // índice no es una operación atómica, dos firmas pueden salir con el mismo índice.
    {
        const unsigned threads = 4;
        const int per_thread = n / int(threads);
        std::atomic<std::uint32_t> shared{0};
        std::vector<int> uses(key.capacity(), 0);
        std::mutex uses_mutex;
        auto worker = [&] {
            for (int i = 0; i < per_thread; ++i) {
                std::uint32_t idx = shared.load();  // leer...
                xmss::sign_at(key, idx, message);   // ...firmar...
                shared.store(idx + 1);              // ...y recién después avanzar: carrera
                std::lock_guard lock(uses_mutex);
                ++uses[idx];
            }
        };
        std::vector<std::thread> pool;
        for (unsigned t = 0; t < threads; ++t) pool.emplace_back(worker);
        for (auto& t : pool) t.join();
        int repeated = int(std::count_if(uses.begin(), uses.end(), [](int u) { return u > 1; }));
        int total = per_thread * int(threads);
        std::cout << std::format("  4 hilos con un contador compartido sin bloqueo: {} firmas, {} índices repetidos ({:.0f} %)\n",
                                 total, repeated, 100.0 * repeated / total);
        auto race = open_csv(o.out / "estado_carrera.csv", "hilos,firmas,indices_repetidos");
        race << std::format("{},{},{}\n", threads, total, repeated);
    }

    for (std::string alg : {"SLH-DSA-SHA2-128f", "SLH-DSA-SHA2-128s"}) {
        PKey k = generate_key(alg);
        int reps = alg.ends_with('s') ? 5 : 30;
        double ms = time_ms([&] { for (int i = 0; i < reps; ++i) sign(k.get(), message, {}); }) / reps;
        report(alg.substr(8) + std::string(", sin estado"), ms);
    }
    std::cout << '\n';
}

}  // namespace

int main(int argc, char** argv) {
#ifdef _WIN32
    SetConsoleOutputCP(CP_UTF8);
#endif
    try {
        Options o = parse(argc, argv);
        if (o.test == "costos") test_costs(o);
        else if (o.test == "reuso") test_reuse(o);
        else if (o.test == "estado") test_state(o);
        else if (o.test == "todo") { test_costs(o); test_reuse(o); test_state(o); }
        else throw std::invalid_argument("prueba desconocida: " + o.test);
        std::cout << "Resultados en " << fs::absolute(o.out).string() << '\n';
    } catch (const std::invalid_argument& e) {
        std::cerr << "error: " << e.what() << "\n\n" << kUsage;
        return 2;
    } catch (const std::exception& e) {
        std::cerr << "error: " << e.what() << '\n';
        return 1;
    }
}
