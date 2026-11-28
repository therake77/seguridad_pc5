#import "../comun.typ": *

= Fundamentos
#seccion(con-mapa: true, sigue: "base", nota: [
  La pirámide es el mapa de esta sección: vamos de abajo hacia arriba, y cada pieza se construye con la anterior.
  La esquina de la cabecera marca en qué pieza estamos. Si alguien se pierde en el hypertree, que mire ahí.
])

== Hash _tweakables_

#grid(
  columns: (1fr, 1.15fr), gutter: 1.2em, align: horizon,
  [
    - Un hash _tweakable_ recibe, además del mensaje, una semilla pública y un _tweak_: $T(#raw("PK.seed"), #raw("ADRS"), M)$.
    - `PK.seed` distingue una clave de otra y `ADRS` distingue la posición dentro de la clave. Cada llamada es, en la práctica, una función distinta.
    - Sin eso, quien busca una preimagen de *cualquiera* de los millones de valores de una firma gana un factor igual al número de objetivos (ataque multiobjetivo).
  ],
  table(
    columns: (auto, auto, 1fr),
    table.header([Función], [Entrada], [Para qué]),
    [`PRF`], [`PK.seed`, `SK.seed`, `ADRS`], [Secretos de WOTS+ y FORS],
    [`PRF_msg`], [`SK.prf`, `opt_rand`, $M$], [El aleatorizador $R$],
    [`H_msg`], [$R$, `PK.seed`, `PK.root`, $M$], [Digest de $m$ bytes],
    [`F`], [`PK.seed`, `ADRS`, $n$ B], [Paso de cadena, hoja FORS],
    [`H`], [`PK.seed`, `ADRS`, $2n$ B], [Nodo interno de un árbol],
    [$T_ell$], [`PK.seed`, `ADRS`, $ell n$ B], [Comprime la pk WOTS+ o las raíces FORS],
  ),
)

#v(0.3em)
#pequeno[Todas devuelven $n$ bytes salvo `H_msg`. 
  *SHAKE:* todo es SHAKE256.
  *SHA2:* SHA-256 con la `ADRS` comprimida a 22 B; `PRF_msg` con HMAC y `H_msg` con MGF1. En los niveles 3 y 5, `H`, $T_ell$, `H_msg` y `PRF_msg` pasan a SHA-512.
]

#speaker-note[_Tweakable_: `PK.seed` y `ADRS` parametrizan cada llamada. Por eso en el pseudocódigo casi todas las llamadas llevan un `ADRS`.]

== ADdReSs (ADRS)

#adrs()
#grid(
  columns: (1fr, 1fr), gutter: 1.2em, align: horizon,
  [
    - *Separación de dominios:* no hay dos llamadas con el mismo par (`PK.seed`, `ADRS`), así que ningún valor sirve en otro contexto.
    - Cada llamada a `F`, `H`, $T_ell$ y `PRF` lleva su `ADRS`: *dónde* está dentro de la estructura.
    - Los dos últimos campos cambian de significado según el tipo. Al cambiar de tipo se ponen a cero.
  ],
  table(
    columns: (auto, 1fr),
    table.header([Tipo], [Dirige a]),
    [`WOTS_HASH`], [El paso $j$ de la cadena $i$],
    [`WOTS_PK`], [Comprimir la pk WOTS+ ($T_"len"$)],
    [`TREE`], [Un nodo de XMSS (altura, índice)],
    [`FORS_TREE`], [Un nodo u hoja de un árbol FORS],
    [`FORS_ROOTS`], [Comprimir las $k$ raíces ($T_k$)],
    [`WOTS_PRF`], [Generar los secretos de WOTS+],
    [`FORS_PRF`], [Generar los secretos de FORS],
  ),
)

#speaker-note[
  No leer la tabla de tipos: basta con decir que cada pieza tiene el suyo y que el detalle está en §4.2 del estándar.
]

// --- Firmas de un solo uso ---
// Lamport–Diffie y Winternitz según Buchmann, Dahmen y Szydlo (2009), §1, con la notación de FIPS 205:
// n en bytes y w = base de los dígitos (el libro llama w a los bits por dígito, aquí lg w).

== Lamport–Diffie (LD-OTS)

#marca("wots")

#pequeno[Usa una función de un solo sentido $f$ de $n$ bytes y un hash $g$. El digest $d = g(M)$ tiene $8n$ bits $d_0, dots, d_(8n-1)$.]
#v(0.2em)
#pasos(
  ([Generación de claves], [
    - Clave privada: $2 dot 8n$ valores aleatorios $x_i [0], x_i [1]$, dos por bit.
    - Clave pública: $y_i [j] = f(x_i [j])$.
    - Coste: $16n$ evaluaciones de $f$.
  ]),
  ([Firma], [
    - Calcular $d = g(M)$.
    - Por cada bit se revela uno de sus dos secretos: $sigma_i = x_i [d_i]$.
    - Coste: ninguna evaluación de $f$. Firma de $8n$ valores.
  ]),
  ([Verificación], [
    - Calcular $d = g(M)$.
    - Aceptar si $f(sigma_i) = y_i [d_i]$ para todo $i$.
    - Coste: $8n$ evaluaciones de $f$.
  ]),
)
#v(0.3em)
#pequeno[Con $n = 16$: clave pública de 4#sym.space.nobreak.narrow;096 B y firma de 2#sym.space.nobreak.narrow;048 B. Un valor de $n$ bytes *por cada bit* firmado.]

#idea[*Una sola vez.* Tras firmar $1011$ y $1110$ con la misma clave, el atacante conoce los dos secretos de los bits 2 y 0, y puede firmar $1010$ y $1111$.]

#speaker-note[
  Es el esquema más simple posible: firmar es revelar. La seguridad solo pide que f sea de un solo sentido.
  El ejemplo de la idea es el Ejemplo 2 del capítulo de Buchmann, Dahmen y Szydlo.
]

== Winternitz (W-OTS)

#pequeno[Un secreto firma $lg(w)$ bits a la vez: el dígito $b in [0, w-1]$ se firma aplicando $f$ $b$ veces. FIPS 205 fija $w = 16$, así que hay $"len"_1 = 8n \/ lg(w) = 2n$ dígitos de mensaje y $"len"_2 = 3$ de checksum.]
#v(0.2em)
#pasos(
  ([Generación de claves], [
    - $"len" = "len"_1 + "len"_2$ valores aleatorios $x_i$.
    - Clave pública: $y_i = f^(w-1)(x_i)$, el final de cada cadena.
    - Coste: $"len"(w-1)$ evaluaciones de $f$.
  ]),
  ([Firma], [
    - Partir $d = g(M)$ en $"len"_1$ dígitos $b_i$ en base $w$.
    - Checksum $c = sum_i (w-1-b_i)$, partido en $"len"_2$ dígitos más.
    - $sigma_i = f^(b_i)(x_i)$ para los $"len"$ dígitos.
    - Coste: hasta $"len"(w-1)$ evaluaciones.
  ]),
  ([Verificación], [
    - Recalcular los $b_i$ del mensaje y del checksum.
    - Aceptar si $f^(w-1-b_i)(sigma_i) = y_i$ para todo $i$.
    - Funciona porque $f^(w-1-b_i)(f^(b_i)(x_i)) = f^(w-1)(x_i)$.
    - Coste: hasta $"len"(w-1)$ evaluaciones.
  ]),
)
#v(0.3em)
#idea[*Tamaño a cambio de tiempo.* Con $n = 16$ y $w = 16$: 35 valores en la firma (560 B) en vez de 128 (2#sym.space.nobreak.narrow;048 B), pero hasta 15 evaluaciones de $f$ por valor.]

#speaker-note[
  Misma estructura que Lamport, pero cada secreto es el inicio de una cadena y la posición en la cadena codifica el dígito.
  Firmar avanza b pasos desde el secreto; verificar recorre los w − 1 − b que faltan hasta la clave pública.
]

== Checksum

#let (b0, b1) = (6, 2)
#let csum(x, y) = (15 - x) + (15 - y)
#grid(
  columns: (1.2fr, 1fr), gutter: 1.2em, align: horizon,
  [
    - *Sin checksum:* de $f^(b_i)(x_i)$ cualquiera calcula $f^(b_i + 1)(x_i)$, una firma válida de $b_i + 1$, sin invertir nada.
    - *Con checksum:* si un dígito sube, $c$ baja, y firmar el nuevo $c$ exige *retroceder* en una cadena: invertir $f$.
    - *Una sola vez:* con dos firmas, el atacante conoce el valor más bajo de cada cadena y firma lo que quede por encima en todas.
  ],
  table(
    columns: (auto, auto, auto),
    table.header([$w = 16$], [Original], [Falsificada]),
    [Dígitos del mensaje], [#b0, #b1], [#(b0 + 1), #b1],
    [$c = sum (15 - b_i)$], [#csum(b0, b1)], [#csum(b0 + 1, b1)],
    [$c$ en base 16], [#calc.quo(csum(b0, b1), 16), #calc.rem(csum(b0, b1), 16)], [#calc.quo(csum(b0 + 1, b1), 16), *#calc.rem(csum(b0 + 1, b1), 16)*],
    [Cadena del checksum], [$f^#calc.rem(csum(b0, b1), 16) (x)$ publicado], text(fill: c-rojo)[$f^#calc.rem(csum(b0 + 1, b1), 16) (x)$: invertir $f$],
  ),
)

#v(0.3em)
#idea[El checksum convierte «puedo avanzar en la cadena» en «tendría que retroceder en otra».]

#speaker-note[
  Diapositiva clave del bloque: aquí se nota si se entiende WOTS+ o solo se copió.
  En la tabla: subir el primer dígito de 6 a 7 baja el checksum de 22 a 21, y su último dígito pasa de 6 a 5. Esa cadena solo publicó f^6(x); obtener f^5(x) es invertir f.
]

== WOTS+: qué cambia

#pequeno[WOTS+ (Hülsing, 2013) conserva las tres fases y el checksum de W-OTS. Lo que cambia es cómo se da cada paso de la cadena.]
#v(0.3em)
#align(center, block(fill: azul-bloque, inset: 0.7em, radius: 4pt)[
  #set align(left)
  #grid(
    columns: (auto, auto), column-gutter: 1.2em, row-gutter: 0.7em, align: (left, left),
    [W-OTS], $c^j (x) = f(c^(j-1)(x))$,
    [WOTS+ (artículo)], $c^j (x) = F_k (c^(j-1)(x) ⊕ r_j)$,
    [WOTS+ en FIPS 205], $c^j (x) = F(#raw("PK.seed"), #raw("ADRS")_(i,j), c^(j-1)(x))$,
  )
])
#v(0.3em)
#table(
  columns: (auto, 1fr, 1fr),
  table.header([], [W-OTS], [WOTS+]),
  [Cada paso], [La misma función $f$ en todas las cadenas], [Una función distinta por cadena y paso: máscara $r_j$ o `ADRS`],
  [Qué se le pide al hash], [Resistencia a colisiones], [Solo segunda preimagen: no hay ataque del cumpleaños],
  [Salida para 128 bits], [256 bits], [128 bits ($n = 16$): firmas de la mitad],
  [Clave pública], [Los $"len"$ finales de cadena], [Comprimida a $n$ bytes con $T_"len"$],
)

#speaker-note[
  En W-OTS, encontrar dos entradas que choquen en cualquier punto de cualquier cadena rompe la prueba de seguridad, y para colisiones basta un ataque del cumpleaños: hace falta el doble de bits.
  WOTS+ mete una máscara distinta antes de cada paso (o, en FIPS 205, una ADRS distinta), así que el atacante tiene que dar con una segunda preimagen de un valor concreto. Eso permite n = 16 bytes para el nivel 1.
  FIPS 205 solo estandarizó la variante «simple» de SPHINCS+: en lugar de máscaras, la PK.seed y la ADRS hacen de cada llamada una función distinta.
]

// --- Merkle y XMSS ---

== Árbol de Merkle (MSS)

#marca("xmss")

#pequeno[Merkle (1979) reduce la validez de $2^(h')$ claves de un solo uso a la de una única clave pública: la raíz de un árbol binario de hashes. Funciona con cualquier firma de un solo uso.]
#v(0.2em)
#pasos(
  color: c-xmss,
  ([Generación de claves], [
    - $2^(h')$ pares de un solo uso $(X_j, Y_j)$.
    - Hojas: $nu_0 [j] = g(Y_j)$.
    - Nodos: $nu_z [j] = g(nu_(z-1) [2j] ‖ nu_(z-1) [2j+1])$.
    - Clave pública: la raíz $nu_(h') [0]$. Privada: las $X_j$, o una semilla y un PRNG.
    - Coste: $2^(h')$ pares y $2^(h'+1) - 1$ evaluaciones de $g$ (_treehash_, con una pila de $h'$ nodos).
  ]),
  ([Firma con la hoja $s$], [
    - $sigma_"OTS"$ = firma de un solo uso de $g(M)$ con $X_s$.
    - Camino de autenticación $A_s = (a_0, dots, a_(h'-1))$: el hermano de cada nodo del camino de la hoja $s$ a la raíz.
    - Firma $= (s, sigma_"OTS", Y_s, A_s)$.
    - $s$ no puede repetirse: el firmante guarda estado.
  ]),
  ([Verificación], [
    - Verificar $sigma_"OTS"$ con $Y_s$.
    - Subir: $p_0 = g(Y_s)$ y $p_z$ es el hash de $p_(z-1)$ y $a_(z-1)$, en el orden que indica el bit $z - 1$ de $s$.
    - Aceptar si $p_(h') = nu_(h') [0]$.
    - Coste: una verificación de un solo uso y $h'$ hashes.
  ]),
)

#speaker-note[
  Cada hoja firma una sola vez, así que el firmante tiene que llevar la cuenta de qué hojas ha usado: ese es el estado. En SLH-DSA, el índice lo elige el hash del mensaje.
]

== MSS: camino de autenticación

#grid(
  columns: (1.15fr, 1fr), gutter: 1.2em, align: horizon,
  xmss(),
  [
    - $a_z = nu_z [floor(s \/ 2^z) ⊕ 1]$: el hermano del nodo del camino a altura $z$.
    - $p_z = g(p_(z-1) ‖ a_(z-1))$ si el bit $z - 1$ de $s$ es 0; si es 1, $g(a_(z-1) ‖ p_(z-1))$.
    - Con $s = 2 = 010_2$: #h(0.2em) $p_1 = g(p_0 ‖ a_0)$, #h(0.2em) $p_2 = g(a_1 ‖ p_1)$, #h(0.2em) $p_3 = g(p_2 ‖ a_2)$.
  ],
)

#pequeno[En FIPS 205, `xmss_node` calcula $nu_z [j]$, `xmss_sign` arma $(sigma_"OTS", A_s)$ y `xmss_pkFromSig` devuelve $p_(h')$.]

#idea[La verificación *reconstruye* una raíz candidata a partir de la firma y la compara con la clave pública. Esta idea vuelve en el hypertree y en FORS.]

== XMSS: qué añade a MSS

#pequeno[XMSS (Buchmann, Dahmen y Hülsing, 2011) es un árbol de Merkle con WOTS+ en las hojas que ya no necesita un hash resistente a colisiones. Lo estandariza el RFC 8391, y cada árbol del hypertree de SLH-DSA es un XMSS.]
#v(0.3em)
#grid(
  columns: (1.75fr, 1fr), gutter: 1em, align: horizon,
  table(
    columns: (auto, 1fr, 1.5fr),
    table.header([], [MSS], [XMSS]),
    [Cada nodo], [Hash de sus dos hijos], [Igual, pero con máscaras. En FIPS 205, con la posición del nodo],
    [Funciones hash], [Una], [Cuatro: cadenas, árbol, claves y mensaje],
    [Hoja], [Hash de la clave pública de un solo uso], [Raíz de un *L-tree* sobre esa clave],
    [¿La firma lleva esa clave?], [Sí], [No: el verificador la recalcula],
    [Claves privadas], [Guardadas o derivadas de una semilla], [Derivadas de una semilla que avanza: _forward secure_],
  ),
  [
    #align(center, ltree(hojas: 5))
    #set text(size: 0.6em)
    Un *L-tree* reduce la clave pública de WOTS+, que son decenas de valores (35 en los conjuntos de 128 bits), a uno solo: la hoja del árbol. Los hashea de dos en dos, con máscaras, hasta que queda uno. El que se queda sin pareja sube sin hashear (en naranja). FIPS 205 lo cambia por un único hash de todos los valores.
  ],
)

#speaker-note[
  Igual que WOTS+ frente a W-OTS: las máscaras antes de cada hash cambian lo que se le pide a la función, de colisiones a segunda preimagen. Por eso n puede ser el nivel de seguridad.
  Las cuatro funciones de la tabla son una familia para las cadenas, otra para el árbol, una PRF para derivar las claves y un hash para el mensaje. En FIPS 205 son F, H y T, PRF y H_msg.
  La prueba de seguridad pide dos cosas: que el hash resista segundas preimágenes y que la función que deriva las claves sea pseudoaleatoria.
  Si preguntan por las fórmulas: en MSS un nodo es g(hijo izquierdo ‖ hijo derecho); en el artículo de XMSS a cada hijo se le aplica un XOR con una máscara del nivel antes de hashear; en FIPS 205 no hay máscaras, y el hash recibe PK.seed y la ADRS del nodo.
  Forward secure: si se filtra la clave privada actual, las firmas anteriores siguen siendo válidas, porque las semillas pasadas no se pueden recuperar.
]

// --- Hypertree ---

== Hypertree

#marca("ht")

#grid(
  columns: (1fr, 1.25fr), gutter: 1em, align: horizon,
  [
    - *_Tree chaining_* (CMSS): en vez de un árbol de altura $h$, $d$ capas de árboles XMSS de altura $h' = h \/ d$.
    - Cada árbol firma, con una de sus hojas WOTS+, la raíz de un árbol de la capa de abajo. La capa 0 firma el mensaje: en SLH-DSA, la pk de FORS.
    - Sigue habiendo $2^h$ hojas abajo, pero generar la clave solo exige el árbol de arriba: 128s necesita $2^9 = 512$ hojas en vez de $2^63$.
  ],
  hypertree(),
)

#speaker-note[
  Es el tree chaining de la §5 del capítulo de Buchmann, Dahmen y Szydlo.
  idx_tree elige qué árbol de cada capa; idx_leaf, la hoja dentro del árbol de la capa 0. Al subir, los h' bits bajos de idx_tree pasan a ser la hoja de la capa siguiente.
]

== Hypertree: las tres fases

#pasos(
  color: c-ht,
  ([Generación de claves], [
    - Solo el árbol XMSS de la capa $d - 1$: `PK.root` es su raíz.
    - Los demás árboles no se guardan: se regeneran desde `SK.seed` cuando hacen falta.
    - Coste: $2^(h')$ claves WOTS+.
  ]),
  ([Firma de $M$ en (`idx_tree`, `idx_leaf`)], [
    - Capa 0: el árbol `idx_tree` firma $M$ con la hoja `idx_leaf`.
    - Capa $j$: se reconstruye la raíz de abajo y la firma el árbol de encima. Los $h'$ bits bajos de `idx_tree` pasan a ser la hoja y el resto, el árbol.
    - $"SIG"_"HT" = (sigma_0, dots, sigma_(d-1))$: $(h + d dot "len") dot n$ B.
    - Coste: $d$ árboles completos, $d dot 2^(h')$ claves WOTS+.
  ]),
  ([Verificación], [
    - Empezar con $p = M$.
    - En cada capa, $p$ pasa a ser la raíz candidata que da `xmss_pkFromSig` con $sigma_j$ y $p$.
    - Subir los índices igual que al firmar.
    - Aceptar si el último $p$ es `PK.root`: *una sola comparación*.
    - Coste: $d$ verificaciones XMSS.
  ]),
)

#speaker-note[
  En CMSS (el libro) la firma incluye también las claves de un solo uso Y_i; en SLH-DSA no, porque WOTS+ las recalcula.
  Firmar cuesta d árboles completos porque cada capa necesita el camino de autenticación de su hoja, y para eso hay que regenerar el árbol entero desde SK.seed.
]

// --- FORS ---

== ¿Por qué FORS?

#marca("fors")

#let p128 = conjuntos.at("128s")
#let bits-forja(p, r) = int(calc.round(p.k * (p.a - calc.log(r, base: 2))))
#grid(
  columns: (1.15fr, 1fr), gutter: 1.2em, align: horizon,
  [
    - En la capa 0, *el mensaje elige la hoja*, y el mensaje lo elige el atacante.
    - Con hasta $2^64$ firmas sobre $2^h$ hojas, las *colisiones de hoja son inevitables*.
    - WOTS+ es de un solo uso: dos firmas con la misma clave filtran posiciones de las cadenas.
    - La hoja tiene que tolerar varios usos: hace falta una firma *de pocos usos* (_few-time_).
  ],
  block(stroke: 0.8pt + c-fors, inset: 0.8em, radius: 4pt, width: 100%)[
    *Cuánto aguanta FORS*
    #set text(size: 0.85em)
    - Tras $r$ firmas con la misma clave FORS, cada árbol tiene a lo sumo $r$ hojas reveladas.
    - Falsificar exige que los $k$ índices caigan en hojas ya reveladas: $p approx (r \/ 2^a)^k$ por intento.
    - 128s ($a = #p128.a$, $k = #p128.k$): $r = 1 -> 2^(-#bits-forja(p128, 1))$, #h(0.3em) $r = 8 -> 2^(-#bits-forja(p128, 8))$.
  ],
)

#v(0.4em)
#idea[De ahí FORS: _Forest Of Random Subsets_.]

== FORS: las tres fases

#let tam(nombre) = {
  let p = conjuntos.at(nombre)
  [#nombre ($a = #p.a$, $k = #p.k$): #fmt(tamanos(p).fors) B]
}
#pasos(
  color: c-fors,
  ([Generación de claves], [
    - $k dot 2^a$ secretos $s k_(i,j)$ derivados con `PRF` de `SK.seed`.
    - Hojas $F(s k_(i,j))$ y $k$ árboles de Merkle de altura $a$.
    - $p k_"FORS" = T_k ("raíz"_0 ‖ dots ‖ "raíz"_(k-1))$.
    - No se publica: la firma una hoja del hypertree.
  ]),
  ([Firma de `md` ($k dot a$ bits)], [
    - Partir `md` en $k$ índices $"idx"_i$ de $a$ bits.
    - En el árbol $i$, revelar $s k_(i, "idx"_i)$ y su camino de autenticación ($a$ nodos).
    - $"SIG"_"FORS"$: $k(1 + a) dot n$ B.
    - Coste: construir los $k$ árboles, $k dot 2^a$ hojas.
  ]),
  ([Verificación], [
    - En cada árbol, hoja $= F(s k_(i,"idx"_i))$ y subir con el camino hasta una raíz candidata.
    - $p k_"FORS"$ candidata $= T_k$ de las $k$ raíces.
    - No se compara con nada: pasa al hypertree, que la autentica.
    - Coste: $k(a + 1)$ hashes.
  ]),
)
#v(0.3em)
#pequeno[Tamaño de $"SIG"_"FORS"$: #tam("128s") #h(1em) · #h(1em) #tam("128f")]

== De HORS a FORS

#pequeno[Las tres son firmas _few-time_: el digest elige un subconjunto de secretos y la firma los revela. Cambia cómo se organizan los secretos.]
#v(0.2em)
#table(
  columns: (auto, 1fr, 1fr, 1fr),
  table.header([], [HORS (2002)], [HORST (SPHINCS, 2015)], [FORS (SPHINCS+, 2019)]),
  [Secretos], [$t$ en un solo conjunto], [$t$ en un solo árbol], [$k$ árboles de $2^a$ hojas],
  [Clave pública], [Los $t$ valores $f(s_j)$], [La raíz del árbol], [$T_k$ de las $k$ raíces],
  [Firma], [$k$ secretos], [$k$ secretos y sus caminos], [$k$ secretos y sus caminos, uno por árbol],
  [Índices], [$k$ índices sobre las mismas $t$ posiciones: pueden repetirse], [Igual que HORS], [El índice $i$ solo elige hoja en el árbol $i$: nunca se repiten],
)
#v(0.3em)
#align(center, fors())

#speaker-note[
  HORS (Reyzin y Reyzin) tiene una clave pública enorme. HORST la comprime con un árbol de Merkle, a cambio de añadir caminos a la firma.
  FORS separa los índices en árboles distintos: con HORST, dos índices iguales revelan un solo secreto y debilitan la firma; con FORS cada índice cae en su propio árbol.
]
