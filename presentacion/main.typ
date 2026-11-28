// SLH-DSA (FIPS 205) — presentación de 20 min.
// Compilar:  typst compile main.typ
// Notas del orador para pdfpc:  typst eval 'query(<pdfpc-file>).first().value' --in main.typ > main.pdfpc
// Las diapositivas están en secciones/, un archivo por sección.
#import "comun.typ": *

#show: diatypst-theme.with(
  aspect-ratio: "16-9",
  footer-title: [SLH-DSA (FIPS 205)],
  footer: self => utils.display-current-heading(level: 1),
  header-right: self => context {
    let marcas = query(<pieza>).filter(m => m.location().page() <= here().page())
    if marcas.len() > 0 { box(mapa-mini(marcas.last().value)); h(0.8em) }
    text(size: 0.8em, weight: "bold", fill: azul, utils.slide-counter.display() + " / " + utils.last-slide-number)
  },
  config-info(
    title: [SLH-DSA (FIPS 205)],
    subtitle: [Firmas digitales basadas en hash, sin estado],
    author: none, // TODO: autor
    date: datetime(year: 2026, month: 11, day: 28),
  ),
)

#set text(font: "Segoe UI", size: 20pt, lang: "es")
#show raw: set text(font: ("Cascadia Mono", "DejaVu Sans Mono"))
#show raw.where(block: true): set text(size: 0.72em)
#set table(inset: (x: 0.5em, y: 0.35em))
#show table: set text(size: 0.68em)
#set list(spacing: 0.75em)

// Apertura

#title-slide()

== Índice

#let secciones = (
  ([Motivación], [Por qué hace falta y por qué basarse en hash]),
  ([Fundamentos], [De la función hash a FORS]),
  ([SLH-DSA: funciones internas], [Generar claves, firmar y verificar]),
  ([SLH-DSA: funciones externas], [La API pública: contexto y aleatoriedad]),
  ([SLH-DSA: parámetros], [Los 12 conjuntos: firmas pequeñas o rápidas]),
)
#v(0.3em)
#grid(
  columns: (auto, auto, 1fr), column-gutter: 1em, row-gutter: 0.9em, align: (right, left, left),
  ..secciones.enumerate().map(((i, (nombre, desc))) => (
    text(fill: azul, weight: "bold", str(i + 1)), text(weight: "medium", nombre), text(fill: c-gris, desc),
  )).flatten(),
)

#include "secciones/01-motivacion.typ"
#include "secciones/02-fundamentos.typ"
#include "secciones/03-internas.typ"
#include "secciones/04-externas.typ"
#include "secciones/05-parametros.typ"
#include "secciones/07-cierre.typ"
