#import "../comun.typ": *

= SLH-DSA: funciones internas
#seccion(con-mapa: true, resaltar: "slh", sigue: "slh")

== Las tres funciones internas

#pequeno[FIPS 205, §9. Reciben la aleatoriedad como parámetro, así que son deterministas y se pueden probar con los vectores de prueba oficiales (ACVP).]
#v(0.2em)
#pasos(
  color: azul,
  ([`slh_keygen_internal`], [
    - Entrada: `SK.seed`, `SK.prf`, `PK.seed`.
    - `PK.root` = raíz del árbol XMSS de la capa $d - 1$.
    - SK: las tres semillas y `PK.root`, $4n$ B.
    - PK: `PK.seed` y `PK.root`, $2n$ B.
  ]),
  ([`slh_sign_internal`], [
    - $R = "PRF"_"msg"$ de `SK.prf`, `opt_rand` y $M$.
    - digest $= H_"msg"$ de $R$, `PK.seed`, `PK.root` y $M$, partido en `md`, `idx_tree` e `idx_leaf`.
    - FORS firma `md` con la clave de esa hoja.
    - El hypertree firma $p k_"FORS"$ en (`idx_tree`, `idx_leaf`).
    - Salida: $R ‖ "SIG"_"FORS" ‖ "SIG"_"HT"$.
  ]),
  ([`slh_verify_internal`], [
    - Rechazar si la longitud de la firma no es la del conjunto.
    - Recalcular el digest con el $R$ de la firma.
    - $p k_"FORS"$ candidata a partir de $"SIG"_"FORS"$ y `md`.
    - Aceptar si `ht_verify` llega a `PK.root`.
  ]),
)

#speaker-note[
  `opt_rand` es aleatorio en la variante hedged y vale PK.seed en la determinista: lo decide la función externa.
  Con n = 16: SK de 64 B y PK de 32 B.
]

== Firma

#align(center, flujo-firma())

#idea[La hoja que firma la elige *el hash del mensaje*. Como no hay contador, no hay estado que guardar.]

#speaker-note[
  ENSAYAR EN VOZ ALTA: es el centro de la charla y la única diapositiva que no se puede improvisar.

  1. $R$ = PRF_msg(SK.prf, opt_rand, M): el aleatorizador. Depende de un secreto, así que el atacante no lo controla.
  2. digest = H_msg(R, PK.seed, PK.root, M): de aquí sale todo lo demás.
  3. El digest se parte en tres trozos: md (para FORS), idx_tree e idx_leaf (para el hypertree).
  4. FORS firma md con la clave FORS que cuelga de la hoja idx_leaf del árbol idx_tree.
  5. El hypertree firma la clave pública de FORS.
  6. La firma es R, SIG_FORS y SIG_HT concatenados.

  Cerrar volviendo a la motivación: no hay contador; la hoja la elige el hash del mensaje. Por eso hace falta FORS abajo (colisiones de hoja) y por eso la firma es grande.
]

== El digest y sus índices

#let bytes-de(p) = (calc.ceil(p.k * p.a / 8), calc.ceil((p.h - p.hp) / 8), calc.ceil(p.hp / 8))
#let (ps, pf) = (conjuntos.at("128s"), conjuntos.at("128f"))
#for p in (ps, pf) { assert.eq(bytes-de(p).sum(), p.m) }

#grid(
  columns: (1fr, 1.1fr), gutter: 1.2em, align: horizon,
  [
    - $"digest" = H_"msg" (R, "PK.seed", "PK.root", M)$ tiene $m$ bytes y se parte en tres trozos.
    - `idx_tree` se queda con $h - h'$ bits y `idx_leaf` con $h'$: juntos eligen una de las $2^h$ hojas.
    - El verificador obtiene los mismos índices porque $R$ viaja en la firma. *Nadie guarda el índice.*
  ],
  table(
    columns: (auto, auto, auto, auto),
    align: (left, left, right, right),
    table.header([Trozo], [Bits], [128s], [128f]),
    [`md`], [$k dot a$], [#bytes-de(ps).at(0) B], [#bytes-de(pf).at(0) B],
    [`idx_tree`], [$h - h'$], [#bytes-de(ps).at(1) B], [#bytes-de(pf).at(1) B],
    [`idx_leaf`], [$h'$], [#bytes-de(ps).at(2) B], [#bytes-de(pf).at(2) B],
    [*Total*], [$m$], [*#ps.m B*], [*#pf.m B*],
  ),
)

#v(0.3em)
- Verificar es barato: unas *#fmt(int(calc.round(verif-hashes(ps) / 100)) * 100)* llamadas a `F`/`H` en 128s, frente a unos *#int(calc.round(firma-hashes(ps) / 1e6)) millones* para firmar.

#idea[El mismo patrón tres veces: FORS, XMSS y el hypertree *reconstruyen*. Solo se compara una vez, al final, contra `PK.root`.]

== Anatomía

#text(size: 0.8em)[*SLH-DSA-128s*: #fmt(tamanos(conjuntos.at("128s")).total) B]
#anatomia("128s")
#v(0.8em)
#text(size: 0.8em)[*SLH-DSA-128f*: #fmt(tamanos(conjuntos.at("128f")).total) B]
#anatomia("128f")
#v(0.5em)
#grid(
  columns: (1fr, auto), align: horizon,
  pequeno[$|"SIG"| = n + k(1+a) n + (h + d dot "len") n$ #h(1em) ($R$ no está a escala)],
  box(fill: azul, inset: 0.5em, radius: 3pt, text(fill: white, size: 0.7em)[→ demo: #mono[inspect doc.sig]]),
)

#speaker-note[
  Aquí va la demo: abrir una firma real con `inspect` y señalar los tres tramos.
  128s: 16 + 2 912 + 4 928 = 7 856. El hypertree son 7 bloques iguales de 704 B (560 WOTS+ + 144 de camino).
]
