#import "../comun.typ": *

= Motivación
#seccion()

== La amenaza del algoritmo de Shor

#grid(
  columns: (1.1fr, 1fr), gutter: 1.2em, align: horizon,
  [
    - *Shor*: factorización y logaritmo discreto en tiempo polinomial.
    - *Grover*: ventaja solo cuadrática en búsquedas. Se compensa duplicando el tamaño.
    - Con firmas no hay _store now, decrypt later_. El problema es cuánto duran: una autoridad de certificación raíz vive *20–30 años*.
  ],
  table(
    columns: 3,
    table.header([Primitiva], [Problema], [Ataque cuántico]),
    [RSA], [Factorización], text(fill: c-rojo)[Shor: roto],
    [ECDSA, EdDSA], [Log. discreto], text(fill: c-rojo)[Shor: roto],
    [AES-128], [Búsqueda], [Grover: $2^64$],
    [SHA-256], [Preimagen], [Grover: $2^128$],
  ),
)

#v(0.4em)
#idea[Una clave que se graba hoy en un dispositivo puede seguir en uso cuando el computador cuántico exista. Por eso la migración empieza ahora.]

#speaker-note[No detenerse: Shor es conocido. Lo nuevo aquí es cuánto duran las claves de firma.]

== Estándares NIST PQC, 2024

#align(center, text(size: 1.15em, table(
  columns: 4, align: (left, left, left, left),
  table.header([*Estándar*], [*Algoritmo*], [*Función*], [*Suposición*]),
  [FIPS 203], [ML-KEM (Kyber)], [Encapsulación de claves], [Retículos],
  [FIPS 204], [ML-DSA (Dilithium)], [Firma], [Retículos],
  table.cell(fill: azul-bloque)[*FIPS 205*],
  table.cell(fill: azul-bloque)[*SLH-DSA (SPHINCS+)*],
  table.cell(fill: azul-bloque)[Firma],
  table.cell(fill: azul-bloque)[*Solo una función hash*],
)))
#v(0.4em)
- Concurso abierto en 2016, selección en 2022 y los tres FIPS publicados el 13 de agosto de 2024.
- Dos firmas con suposiciones distintas a propósito: si los retículos caen, SLH-DSA no cae con ellos.
- FN-DSA (Falcon) va en un estándar aparte, FIPS 206. En 2025 se eligió HQC como KEM de respaldo.

#idea[ML-DSA es el de uso general. SLH-DSA es el *respaldo conservador*: más grande y más lento, pero se apoya solo en una función hash.]

== La ventaja de una firma basada en hash

#grid(
  columns: (1fr, 1fr), gutter: 1.2em, align: horizon,
  [
    - La suposición es mínima: la seguridad depende solo de propiedades de una función hash.
    - Sin retículos, códigos ni isogenias, *no hay estructura algebraica* que explotar.
    - Grover baja la búsqueda de preimagen de $2^(8n)$ a $approx 2^(4n)$, y se compensa con el tamaño de salida $n$.
    - Si SHA-256 o SHAKE caen, cae casi todo lo demás también.
  ],
  table(
    columns: (auto, 1fr),
    table.header([Propiedad], [Qué tiene que ser difícil]),
    [Preimagen], [Dado $y$, hallar $x$ con $H(x) = y$],
    [Segunda preimagen], [Dado $x$, hallar $x' != x$ con $H(x') = H(x)$],
    [PRF], [Sin la clave, distinguir la salida de una función aleatoria],
    [_Colisiones_], [*No se necesita*: el mensaje se mezcla con un valor aleatorio antes de firmarse],
  ),
)

== SLH-DSA es _stateless_

#grid(
  columns: (1fr, 1fr), gutter: 1.2em, align: horizon,
  [
    - XMSS y LMS (RFC 8391, RFC 8554) ya existían, y son más pequeños y más rápidos.
    - Pero tienen estado: cada firma consume un índice, y *reusar un índice los rompe*.
    - Guardar ese estado es frágil: basta restaurar una copia de seguridad o clonar una máquina virtual para repetir un índice.
  ],
  table(
    columns: (auto, 1fr, 1fr), align: (left, center, center),
    table.header([], [XMSS / LMS], [SLH-DSA]),
    [Estado], [Sí: un índice], [No],
    [Firmas por clave], [$2^h$, p. ej. $2^10$–$2^20$], [$2^64$],
    [Firma], [≈ 1–3 KB], [7,8–50 KB],
    [Estándar], [SP 800-208], [FIPS 205],
  ),
)

#v(0.6em)
#align(center, block(
  fill: azul, inset: 1em, radius: 4pt,
  text(fill: white, size: 1.15em)[El precio de no tener estado: firmas de *7,8 a 50 KB*],
))

#speaker-note[
  Decir aquí cuál es el precio: el resto de la charla gira alrededor de él.
  Todo lo que viene es cómo se consigue firmar sin contador, y cuánto cuesta.
]
