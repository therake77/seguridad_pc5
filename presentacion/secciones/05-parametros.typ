#import "../comun.typ": *

= SLH-DSA: parámetros
#seccion(con-mapa: true)

== Los 12 conjuntos

#align(center, block(fill: azul-bloque, inset: 0.5em, radius: 3pt)[
  *Nivel* 1 / 3 / 5 #h(0.8em) × #h(0.8em) *SHA2* o *SHAKE* #h(0.8em) × #h(0.8em) *s* (_small_) o *f* (_fast_) #h(0.8em) = 12
])
#v(0.2em)
#align(center, table(
  columns: 12, align: center,
  table.header([*Conjunto*], [$n$], [$h$], [$d$], [$h'$], [$a$], [$k$], [len], [PK], [SK], [*Firma*], [Nivel]),
  ..conjuntos.pairs().map(((nombre, p)) => (
    nombre, str(p.n), str(p.h), str(p.d), str(p.hp), str(p.a), str(p.k), str(wots-len(p)),
    str(pk-bytes(p)), str(sk-bytes(p)), [*#fmt(p.firma)*], str(p.nivel),
  )).flatten(),
))
#align(center, pequeno[
  $n$: bytes de seguridad · $h$: altura total · $d$: capas · $h' = h\/d$ · $a$, $k$: FORS · len: cadenas WOTS+ \
  Nivel 1, 3 y 5: tan difícil como buscar una clave de AES-128, AES-192 y AES-256. \
  Tamaños en bytes, idénticos para SHA2 y SHAKE (FIPS 205, Tabla 2).
])

#speaker-note[No leer la tabla: señalar los tres ejes y dejarla como referencia.]

== _Small_ frente a _fast_

#let (ps, pf) = (conjuntos.at("128s"), conjuntos.at("128f"))

#grid(
  columns: (1fr, 1fr), gutter: 1.2em,
  block(stroke: 0.8pt + c-wots, inset: 0.8em, radius: 4pt, width: 100%)[
    *128s*: $d = #ps.d$, $h' = #ps.hp$
    - Firmar: #ps.d árboles × #calc.pow(2, ps.hp) hojas
    - Firma de *#fmt(ps.firma) B*
  ],
  block(stroke: 0.8pt + c-fors, inset: 0.8em, radius: 4pt, width: 100%)[
    *128f*: $d = #pf.d$, $h' = #pf.hp$
    - Firmar: #pf.d árboles × #calc.pow(2, pf.hp) hojas
    - Firma de *#fmt(pf.firma) B*
  ],
)

#v(0.3em)
- Firmar con 128f es ≈ #calc.round(firma-hashes(ps) / firma-hashes(pf))× más rápido.
- 128f, en cambio, *verifica más despacio*: ≈ #dec(calc.round(verif-hashes(pf) / verif-hashes(ps), digits: 1))× más hashes, porque hay que recorrer #pf.d cadenas WOTS+ en vez de #ps.d.
- La firma más pequeña de SLH-DSA ocupa ≈ #calc.round(ps.firma / 256)× lo que una de RSA-2048.

#align(right, pequeno[Factores estimados contando llamadas a $F$ y $H$.])
