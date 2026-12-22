"""Prueba 4 (agotamiento a escala de país) y gráficos del artículo.

Lee los CSV que escribe `firmador todo` en resultados/, calcula la simulación de
agotamiento de hojas y deja las figuras en SVG en figuras/.

    python scripts/graficos.py [--resultados resultados] [--figuras figuras]

Necesita matplotlib (pip install matplotlib).
"""

import argparse
import csv
import math
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

# Paleta: SLH-DSA en azul, XMSS en naranja (siempre el mismo color para el mismo esquema).
AZUL, NARANJA = "#257de0", "#f47230"
SECUENCIAL = ["#9dc8f7", "#519ced", "#1757ac"]  # alturas 10, 16, 20: claro -> oscuro
TEXTO, TEXTO_2, REJILLA = "#191919", "#666666", "#e6e6e6"

plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "font.size": 9,
    "axes.edgecolor": TEXTO_2,
    "axes.labelcolor": TEXTO,
    "xtick.color": TEXTO_2,
    "ytick.color": TEXTO_2,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": True,
    "grid.color": REJILLA,
    "grid.linewidth": 0.6,
    "legend.frameon": False,
    "svg.fonttype": "none",
})

# ------------------------------------------------------------------ supuestos
# Prueba 4: perfiles de uso de una firma digital ciudadana. Son supuestos
# razonables, no datos oficiales; el artículo los declara como tales.
VIGENCIA_ANOS = 4
PERFILES = [
    # nombre, firmas por año, personas o entidades con ese perfil
    ("Ciudadano común", 30, 25_000_000),
    ("Profesional independiente", 15 * 250, 1_000_000),
    ("Notario o funcionario", 300 * 250, 20_000),
    ("Sistema automático de una entidad", 20_000 * 365, 2_000),
]
ALTURAS = [10, 16, 20]


def leer(path):
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def ajuste_keygen(costos):
    """Ajusta log2(ms) = a + b·h con las alturas medidas de XMSS."""
    xs = [int(r["h"]) for r in costos if r["esquema"] == "XMSS"]
    ys = [math.log2(float(r["keygen_ms"])) for r in costos if r["esquema"] == "XMSS"]
    n = len(xs)
    mx, my = sum(xs) / n, sum(ys) / n
    b = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sum((x - mx) ** 2 for x in xs)
    a = my - b * mx
    return a, b


def keygen_ms(costos, h):
    for r in costos:
        if r["esquema"] == "XMSS" and int(r["h"]) == h:
            return float(r["keygen_ms"]), True
    a, b = ajuste_keygen(costos)
    return 2 ** (a + b * h), False


# ------------------------------------------------------------------ prueba 4


def agotamiento(costos, salida):
    filas = []
    for nombre, por_ano, cantidad in PERFILES:
        for h in ALTURAS:
            hojas = 2 ** h
            dias = hojas / (por_ano / 365)
            claves = max(1, math.ceil(por_ano * VIGENCIA_ANOS / hojas))
            ms, medido = keygen_ms(costos, h)
            filas.append({
                "perfil": nombre,
                "firmas_por_ano": por_ano,
                "cantidad": cantidad,
                "h": h,
                "dias_hasta_agotar": round(dias, 2),
                "claves_por_vigencia": claves,
                "claves_por_ano_total": round(cantidad * claves / VIGENCIA_ANOS),
                "keygen_s": round(ms / 1000, 2),
                "keygen_medido": int(medido),
                "cpu_horas_por_ano": round(cantidad * claves / VIGENCIA_ANOS * ms / 3.6e6, 1),
            })
    with open(salida, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(filas[0]))
        w.writeheader()
        w.writerows(filas)
    return filas


# ------------------------------------------------------------------ figuras


def fig_keygen(costos, destino):
    fig, ax = plt.subplots(figsize=(5.2, 3.0))
    a, b = ajuste_keygen(costos)
    xs_med = [int(r["h"]) for r in costos if r["esquema"] == "XMSS"]
    ys_med = [float(r["keygen_ms"]) / 1000 for r in costos if r["esquema"] == "XMSS"]
    h_fin = 30
    hs = list(range(min(xs_med), h_fin + 1))
    ax.plot(hs, [2 ** (a + b * h) / 1000 for h in hs], color=NARANJA, lw=1.5, ls=(0, (4, 3)))
    ax.plot(xs_med, ys_med, color=NARANJA, lw=2, marker="o", ms=5, markeredgecolor="white", markeredgewidth=1.5)
    ax.text(xs_med[-1] - 0.3, ys_med[-1] * 3, "XMSS medido", color=TEXTO, fontsize=8, ha="right")
    ax.text(25.5, 2 ** (a + b * 25.5) / 1000 / 8, "extrapolado", color=TEXTO, fontsize=8, ha="left")

    for r in costos:
        if r["esquema"] == "SLH-DSA" and r["parametro"] == "SHA2-128s":
            y = float(r["keygen_ms"]) / 1000
            ax.axhline(y, color=AZUL, lw=1.5)
            ax.text(19, y * 2, f"SLH-DSA-SHA2-128s: {y * 1000:.0f} ms y $2^{{64}}$ firmas",
                    color=TEXTO, fontsize=8)

    for seg, txt in [(60, "1 min"), (3600, "1 hora"), (86400, "1 día"), (86400 * 365, "1 año")]:
        ax.axhline(seg, color=TEXTO_2, lw=0.6, ls=":")
        ax.text(min(xs_med) - 0.3, seg * 1.3, txt, color=TEXTO_2, fontsize=7, va="bottom")

    ax.set_yscale("log")
    ax.set_xlabel("altura h del árbol XMSS  (la clave sirve para $2^h$ firmas)")
    ax.set_ylabel("tiempo de generar la clave (s)")
    ax.set_xlim(min(xs_med) - 0.5, h_fin + 0.5)
    fig.tight_layout()
    fig.savefig(destino, bbox_inches="tight")
    plt.close(fig)


def fig_reuso(reuso, destino, hashes_por_s):
    fig, ax = plt.subplots(figsize=(5.2, 3.0))
    filas = [r for r in reuso if int(r["repeticiones"]) >= 2]
    q = [int(r["repeticiones"]) for r in filas]
    med = [float(r["log2_intentos_mediana"]) for r in filas]
    p10 = [float(r["log2_intentos_p10"]) for r in filas]
    p90 = [float(r["log2_intentos_p90"]) for r in filas]
    ax.fill_between(q, p10, p90, color=NARANJA, alpha=0.18, lw=0)
    ax.plot(q, med, color=NARANJA, lw=2, marker="o", ms=5, markeredgecolor="white", markeredgewidth=1.5)
    ax.text(q[0] + 0.15, med[0], "mediana", color=TEXTO, fontsize=8, va="center")
    ax.text(5.6, 23, "banda: del 10 % al 90 % de los casos", color=TEXTO_2, fontsize=7.5)

    referencias = [
        (math.log2(hashes_por_s * 60), "1 núcleo, 1 minuto"),
        (math.log2(hashes_por_s * 4 * 3600), "PC de 4 núcleos, 1 hora"),
        (math.log2(1e10 * 86400), "una GPU, 1 día (~$10^{10}$ hash/s)"),
    ]
    for y, txt in referencias:
        ax.axhline(y, color=TEXTO_2, lw=0.6, ls=":")
        ax.text(8.1, y, txt, color=TEXTO_2, fontsize=7, va="bottom", ha="right")
    ax.set_xlabel("firmas hechas con el mismo índice")
    ax.set_ylabel("costo de falsificar (log$_2$ de hashes)")
    ax.set_xticks(q)
    ax.set_ylim(0, 80)
    fig.tight_layout()
    fig.savefig(destino, bbox_inches="tight")
    plt.close(fig)


def fig_agotamiento(filas, destino):
    fig, ax = plt.subplots(figsize=(5.8, 3.3))
    perfiles = [p[0] for p in PERFILES]
    alto = 0.26
    for j, h in enumerate(ALTURAS):
        ys = [i + (j - 1) * alto for i in range(len(perfiles))]
        dias = [next(f["dias_hasta_agotar"] for f in filas if f["perfil"] == p and f["h"] == h) for p in perfiles]
        ax.barh(ys, dias, height=alto - 0.04, color=SECUENCIAL[j], label=f"h = {h}  ({2 ** h:,} firmas)".replace(",", " "))
    ax.axvline(VIGENCIA_ANOS * 365, color=TEXTO, lw=1, ls="--")
    ax.text(VIGENCIA_ANOS * 365 * 1.2, -0.55, f"vigencia del certificado ({VIGENCIA_ANOS} años)",
            color=TEXTO, fontsize=7.5, va="bottom")
    ax.set_xscale("log")
    ax.set_yticks(range(len(perfiles)))
    ax.set_yticklabels(perfiles)
    ax.set_ylim(len(perfiles) - 0.5, -0.75)
    ax.set_xlabel("días hasta agotar la clave XMSS")
    ax.grid(axis="y", visible=False)
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.2), ncol=3, fontsize=7.5)
    fig.tight_layout()
    fig.savefig(destino, bbox_inches="tight")
    plt.close(fig)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--resultados", default="resultados")
    ap.add_argument("--figuras", default="figuras")
    args = ap.parse_args()
    res, figs = Path(args.resultados), Path(args.figuras)
    figs.mkdir(parents=True, exist_ok=True)

    costos = leer(res / "costos.csv")
    reuso = leer(res / "reuso.csv")
    escenario = leer(res / "reuso_escenario.csv")[0]

    # Velocidad de hash del atacante medida en la falsificación real del escenario.
    hashes_por_s = 4e6
    if int(escenario["falsificada"]) and float(escenario["segundos"]) > 0:
        hashes_por_s = int(escenario["intentos_reales"]) / float(escenario["segundos"]) / int(escenario["hilos"])

    filas = agotamiento(costos, res / "agotamiento.csv")
    fig_keygen(costos, figs / "keygen.svg")
    fig_reuso(reuso, figs / "reuso.svg", hashes_por_s)
    fig_agotamiento(filas, figs / "agotamiento.svg")

    print(f"hashes/s por núcleo (atacante): {hashes_por_s:,.0f}")
    print("Prueba 4 - agotamiento:")
    for f in filas:
        print(f"  {f['perfil']:<34} h={f['h']:>2}  {f['dias_hasta_agotar']:>12,.1f} días  "
              f"claves/año (país): {f['claves_por_ano_total']:>12,}  keygen {f['keygen_s']:>10,.1f} s"
              f"{'' if f['keygen_medido'] else ' (extrap.)'}  CPU·h/año {f['cpu_horas_por_ano']:>12,.1f}")
    print(f"Figuras en {figs.resolve()}")


if __name__ == "__main__":
    main()
