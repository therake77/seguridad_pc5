#import "../comun.typ": *

= SLH-DSA: funciones externas
#seccion(con-mapa: true, resaltar: "slh", sigue: "slh")

== Las tres funciones externas

#pequeno[FIPS 205, §10. Son la API pública: generan la aleatoriedad, añaden el contexto y separan dominios antes de llamar a las internas.]
#v(0.2em)
#pasos(
  color: azul,
  ([`slh_keygen`], [
    - `SK.seed`, `SK.prf` y `PK.seed`: $n$ bytes cada una de un generador aleatorio aprobado.
    - Llama a `slh_keygen_internal`.
    - Aquí la aleatoriedad es crítica: si el generador falla, la clave queda comprometida.
  ]),
  ([`slh_sign`], [
    - Rechazar si `ctx` tiene más de 255 bytes.
    - `addrnd`: $n$ bytes aleatorios (_hedged_) u omitido (determinista).
    - $M' = #mono[`0x00`] ‖ "len"("ctx") ‖ "ctx" ‖ M$.
    - Llama a `slh_sign_internal`.
    - Variante `hash_slh_sign`: firma $"PH"(M)$ con $#mono[`0x01`]$ y el OID de `PH`.
  ]),
  ([`slh_verify`], [
    - Falso si `ctx` tiene más de 255 bytes.
    - Construye el mismo $M'$.
    - Llama a `slh_verify_internal`.
    - Sin el mismo `ctx`, la firma no verifica.
  ]),
)

== Codificación del mensaje

#table(
  columns: (auto, 1fr), align: (left, left),
  table.header([*Variante*], [*Mensaje que se firma*]),
  [Pura], [$M' = #mono[`0x00`] ‖ "len"("ctx") ‖ "ctx" ‖ M$],
  [Pre-hash (HashSLH-DSA)], [$M' = #mono[`0x01`] ‖ "len"("ctx") ‖ "ctx" ‖ "OID"("PH") ‖ "PH"(M)$],
)

- `ctx`: hasta 255 bytes, separa aplicaciones (vacío por defecto).
- El byte inicial impide que una firma pura se haga pasar por una pre-hash, y al revés.
- Pre-hash sirve cuando $M$ es enorme o la firma se hace en un HSM que solo recibe el digest. `PH` es, por ejemplo, SHA-256, SHA-512 o SHAKE256.

#idea[OpenSSL documenta exactamente esta codificación e implementa *solo la variante pura*: el pre-hash queda a cargo del usuario.]

== Determinista vs _hedged_

#grid(
  columns: (1fr, 1fr), gutter: 1.2em,
  block(stroke: 0.8pt + c-gris, inset: 0.8em, radius: 4pt, width: 100%)[
    *Determinista*
    - `opt_rand = PK.seed`
    - El mismo $M$ da la misma firma.
    - Reproducible: útil para pruebas.
  ],
  block(stroke: 1.5pt + azul, inset: 0.8em, radius: 4pt, width: 100%)[
    *_Hedged_* (por defecto)
    - `opt_rand` = $n$ bytes aleatorios.
    - $R = "PRF_msg"("SK.prf", "opt_rand", M)$
    - Dos firmas del mismo $M$ difieren.
  ],
)

#v(0.4em)
- _Hedged_ protege contra ataques de canal lateral y de inyección de faltas que necesitan repetir exactamente el mismo cómputo.
- Si el generador aleatorio falla al firmar, la firma sigue siendo segura: $R$ también depende de `SK.prf`, que es secreto. Solo se pierde esa protección extra y la firma queda como determinista.
