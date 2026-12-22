// Artículo: firmas con estado (XMSS) frente a firmas sin estado (SLH-DSA, FIPS 205).
//
// Compilar desde la carpeta slh-dsa/ (el artículo lee los CSV y figuras del experimento):
//   typst compile --root . articulo/main.typ
//
// Las tablas del experimento se generan directamente desde firmador/resultados/*.csv,
// así que si se vuelve a correr el experimento basta con recompilar.

#let res(nombre) = csv("../firmador/resultados/" + nombre, row-type: dictionary)
#let costos = res("costos.csv")
#let reuso = res("reuso.csv")
#let escenario = res("reuso_escenario.csv").first()
#let estado = res("estado.csv")
#let carrera = res("estado_carrera.csv").first()
#let agot = res("agotamiento.csv")

// Número con separador de miles (espacio fino) y coma decimal.
#let num(x, dec: 0) = {
  let v = float(x)
  let entero = calc.floor(v)
  let s = str(int(entero))
  let out = ""
  let i = s.len()
  while i > 3 {
    out = "\u{202F}" + s.slice(i - 3, i) + out
    i -= 3
  }
  out = s.slice(0, i) + out
  if dec > 0 {
    let frac = calc.round(v - entero, digits: dec)
    let f = str(calc.round(frac * calc.pow(10, dec)))
    if int(f) >= calc.pow(10, dec) { return num(entero + 1, dec: dec) }
    while f.len() < dec { f = "0" + f }
    out += "," + f
  }
  out
}

#set document(title: [Firmas con estado frente a firmas sin estado: XMSS y SLH-DSA])
#set page(paper: "a4", margin: (x: 2.2cm, y: 2.3cm), numbering: "1")
#set text(font: "Libertinus Serif", size: 11pt, lang: "es")
#set par(justify: true, leading: 0.62em, spacing: 1em)
#set heading(numbering: "1.1", supplement: [sección])
#show heading.where(level: 1): set block(above: 1.6em, below: 0.9em)
#show heading.where(level: 2): set block(above: 1.3em, below: 0.7em)
#show raw: set text(font: "DejaVu Sans Mono", size: 0.85em)
#set table(stroke: (x, y) => (top: if y <= 1 { 0.6pt } else { 0pt }, bottom: 0.6pt + luma(200)), inset: (x: 0.5em, y: 0.4em))
#show table: set text(size: 0.9em)
#show figure.where(kind: table): set figure.caption(position: top)
#show figure.caption: set text(size: 0.9em)
#set math.equation(numbering: "(1)")

#let nota(cuerpo) = block(
  width: 100%, inset: (x: 0.9em, y: 0.7em), radius: 3pt,
  fill: rgb("#eef5fd"), stroke: (left: 2.5pt + rgb("#257de0")),
  cuerpo,
)

// ------------------------------------------------------------------ portada

#align(center)[
  #text(size: 17pt, weight: "bold")[Firmas con estado frente a firmas sin estado:\ por qué XMSS no escala a la firma digital ciudadana\ y qué resuelve SLH-DSA (FIPS 205)]
  #v(0.6em)
  #text(size: 11pt)[Nombre del autor] // TODO: autor(es)
  #h(0.5em) · #h(0.5em)
  #text(size: 11pt)[Seguridad de Sistemas de Información] // TODO: curso y sección
  #h(0.5em) · #h(0.5em)
  #text(size: 11pt)[Diciembre de 2026]
]

#v(0.8em)
#block(inset: (x: 1.5em))[
  #set par(justify: true)
  #text(weight: "bold")[Resumen.]
  Las firmas digitales que usamos hoy (DSA, ECDSA, RSA) se apoyan en problemas que un computador cuántico resolvería con el algoritmo de Shor. Las firmas basadas en funciones hash son la alternativa más conservadora, pero las primeras que se estandarizaron, XMSS y LMS, tienen *estado*: cada firma gasta un índice que no se puede volver a usar. En este trabajo repasamos de dónde vienen las firmas digitales y qué servicios de seguridad entregan, explicamos el papel de las funciones SHA y presentamos SLH-DSA (FIPS 205), la firma basada en hash *sin estado* que el NIST publicó en 2024. La parte experimental compara una implementación propia de XMSS con SLH-DSA de OpenSSL en el escenario de una firma digital para todos los ciudadanos de un país. Medimos cuatro cosas: el costo de generar claves según cuántas firmas deben admitir, qué pasa cuando un índice se repite (logramos falsificar una firma XMSS que el verificador acepta después de restaurar una copia de seguridad), el costo de mantener el estado y cuándo se agotan las claves según el perfil de uso. La conclusión es que XMSS es más pequeño y rápido, pero su seguridad depende de una disciplina operativa que no se puede exigir a millones de personas; SLH-DSA paga ese problema con firmas de 7,8 a 50 KB.
]

#v(0.4em)

= Introducción

Una firma digital permite que cualquiera compruebe que un documento lo firmó quien dice haberlo firmado y que nadie lo cambió después. En muchos países tiene el mismo valor legal que una firma manuscrita; en el Perú, por ejemplo, lo establece la Ley 27269 de Firmas y Certificados Digitales @ley27269, y el DNI electrónico lleva certificados para firmar.

Casi todas las firmas en uso dependen de la factorización de enteros (RSA) o del logaritmo discreto (DSA, ECDSA, EdDSA). Ambos problemas los resuelve en tiempo polinomial el algoritmo de Shor @shor1994 en un computador cuántico suficientemente grande. Por eso el NIST publicó en 2024 tres estándares poscuánticos, entre ellos SLH-DSA (FIPS 205) @fips205, y en 2026 fijó el calendario para retirar RSA y las curvas elípticas: dejan de estar permitidos al terminar 2035 @ir8547.

SLH-DSA no fue la primera firma basada en hash estandarizada. Antes estaban XMSS @rfc8391 y LMS @rfc8554, que el NIST aprobó en 2020 en la SP 800-208 @sp800-208. Son más pequeñas y más rápidas, pero tienen un requisito incómodo: el firmante debe recordar qué claves de un solo uso ya gastó. A ese contador se le llama _estado_, y si alguna vez se repite, el esquema se rompe.

La pregunta de este trabajo es concreta: *¿sirve una firma con estado como XMSS para la firma digital de todos los ciudadanos de un país?* Para responderla primero damos el contexto (secciones 2 a 6), después la medimos (@experimento) y discutimos qué significan los resultados (@discusion).

= Firmas digitales y servicios de seguridad <servicios-sec>

== Qué garantiza una firma

Un esquema de firma tiene tres algoritmos: `KeyGen` produce un par de claves, `Sign` usa la clave privada para firmar un mensaje y `Verify` usa la clave pública para aceptar o rechazar. Si el esquema es seguro, nadie sin la clave privada puede producir una firma válida para un mensaje nuevo (esto se llama _infalsificabilidad existencial_, EUF-CMA).

De esa propiedad salen los servicios de seguridad que entrega la firma (@servicios). Conviene notar que la firma *no* da confidencialidad: el documento firmado sigue siendo legible por cualquiera.

#figure(
  table(
    columns: (auto, 1fr, 1fr), align: (left, left, left),
    table.header([*Servicio*], [*Qué significa*], [*Por qué lo da la firma*]),
    [Autenticación de origen], [El documento viene de quien dice venir.], [Solo el dueño de la clave privada puede producir la firma.],
    [Integridad], [El documento no cambió desde que se firmó.], [Cambiar un bit cambia el hash y la firma deja de verificar.],
    [No repudio], [El firmante no puede negar después que firmó.], [Si nadie más pudo firmar, la firma es prueba ante terceros.],
    [Confidencialidad], [Solo el destinatario puede leerlo.], [*No la da*: hace falta cifrado aparte.],
  ),
  caption: [Servicios de seguridad de una firma digital.],
) <servicios>

El no repudio es el servicio más exigente, porque depende de que *nadie más* haya podido firmar nunca. Si existe cualquier forma de falsificar, por pequeña que sea, el firmante puede decir con razón «esa firma no es mía» y nadie puede demostrar lo contrario. Esto importa en la @discusion: cuando XMSS repite un índice, lo primero que se pierde es el no repudio.

== DSA y la familia DSS

El _Digital Signature Algorithm_ (DSA) fue propuesto por el NIST en 1991 y publicado en 1994 como FIPS 186, el _Digital Signature Standard_ @fips186-5. Es una variante de las firmas de ElGamal y Schnorr sobre el grupo multiplicativo de un primo grande, y su seguridad depende de que el logaritmo discreto sea difícil. Las revisiones posteriores del estándar añadieron RSA, ECDSA (DSA sobre curvas elípticas, con claves mucho más cortas) y, en FIPS 186-5 de 2023, EdDSA. Esa misma revisión retiró DSA para generar firmas nuevas: ya solo se acepta para verificar firmas antiguas.

DSA tiene una debilidad que sirve de antecedente directo a este trabajo. Para cada firma se elige un número aleatorio $k$ que *jamás* debe repetirse: con dos firmas que usen el mismo $k$ se despeja la clave privada con álgebra de secundaria. En 2010 así se extrajo la clave con la que Sony firmaba el software de la PlayStation 3, porque su implementación de ECDSA usaba siempre el mismo $k$ @fail0verflow. Las firmas basadas en hash con estado tienen un problema muy parecido: el índice cumple el papel de $k$, y repetirlo también es catastrófico.

== Limitaciones de las firmas clásicas

- *Dependen de un problema matemático concreto.* Si alguien resuelve el logaritmo discreto o la factorización, todas caen a la vez. Shor hace exactamente eso.
- *Dependen de la aleatoriedad.* Un $k$ repetido o sesgado filtra la clave privada.
- *Dependen de una función hash.* Todas firman el hash del mensaje, no el mensaje. Si la función hash permite colisiones, la firma de un documento vale también para otro.

= Funciones hash SHA

Una función hash criptográfica toma un mensaje de cualquier tamaño y devuelve un resumen de tamaño fijo. Se le piden tres propiedades:

- *Resistencia a preimagen:* dado $y$, es difícil hallar $x$ con $H(x) = y$.
- *Resistencia a segunda preimagen:* dado $x$, es difícil hallar otro $x' != x$ con $H(x') = H(x)$.
- *Resistencia a colisiones:* es difícil hallar cualquier par $x != x'$ con $H(x) = H(x')$.

La familia SHA la definió el NIST. SHA-0 (1993) se retiró casi de inmediato y SHA-1 (1995) dominó durante dos décadas, hasta que en 2017 se publicó la primera colisión práctica, SHAttered @shattered: dos PDF distintos con el mismo SHA-1. Para una firma eso es grave, porque una firma sobre el primer PDF verifica también sobre el segundo. SHA-2 (SHA-224 a SHA-512, FIPS 180 @fips180-4) llegó en 2001 y es el estándar actual; SHA-3 (FIPS 202 @fips202), con un diseño interno completamente distinto, se publicó en 2015 como respaldo.

En las firmas clásicas el hash es un componente más. En las firmas basadas en hash *es todo el esquema*: no hay ningún otro problema matemático detrás. Eso tiene una ventaja importante frente al cómputo cuántico. Grover @grover1996 solo acelera la búsqueda de preimágenes de forma cuadrática: encontrar una preimagen de SHA-256 baja de $2^256$ a unas $2^128$ operaciones, que sigue siendo inalcanzable. Además, SLH-DSA no necesita resistencia a colisiones del hash (mezcla el mensaje con un valor aleatorio antes de firmar), solo resistencia a preimagen y a segunda preimagen, que son propiedades más fuertes y mejor estudiadas.

= La amenaza cuántica

El algoritmo de Shor rompe RSA, DSA, ECDSA y EdDSA. No existe todavía un computador cuántico capaz de ejecutarlo con claves reales, pero el problema de las firmas es su vida útil. Una autoridad de certificación raíz puede durar 20 o 30 años, y un DNI electrónico emitido hoy seguirá en circulación varios años. Si en ese plazo aparece el computador cuántico, cualquiera podría fabricar firmas a nombre de cualquier ciudadano.

Por eso el NIST estandarizó en agosto de 2024 ML-KEM (FIPS 203) para intercambio de claves y dos firmas: ML-DSA (FIPS 204), basada en retículos, y SLH-DSA (FIPS 205), basada solo en hash. Tener dos firmas con fundamentos distintos es intencional: si algún día se rompen los retículos, SLH-DSA no cae con ellos. En octubre de 2026 el NIST publicó la versión final del IR 8547 @ir8547, que pone fecha al fin de las firmas clásicas: quedan desaprobadas entre 2031 y 2035 y prohibidas desde el 31 de diciembre de 2035.

= Firmas basadas en hash: de Lamport a XMSS

== Firmas de un solo uso

La idea más simple es de Lamport (1979) @lamport1979. La clave privada son pares de números aleatorios, uno para cada bit del mensaje, y la clave pública son sus hashes. Para firmar se revela, por cada bit, el número que corresponde a su valor. Verificar es hashear lo revelado y compararlo con la clave pública. Es seguro mientras el hash sea seguro, pero *cada clave solo sirve para una firma*: con dos firmas el atacante ya conoce valores de ambos lados y puede combinarlos.

WOTS+ (Winternitz OTS+) @hulsing2013 reduce el tamaño usando *cadenas de hash*. El hash del mensaje se parte en dígitos de 4 bits ($w = 16$); para cada dígito $d$ hay una cadena que parte de un valor secreto y se hashea $w - 1 = 15$ veces, y la firma revela el valor en la posición $d$. Quien verifica avanza la cadena $15 - d$ pasos y debe llegar a la clave pública. Como avanzar una cadena es fácil pero retroceder no, el atacante podría tomar una firma y *subir* dígitos. Para impedirlo se añade un _checksum_:

$ C = sum_(i=1)^(64) (w - 1 - d_i) $

que también se firma. Si el atacante sube un dígito del mensaje, el checksum baja, y para bajarlo tendría que retroceder una cadena. Con un solo mensaje firmado esto es imposible. Con *dos* mensajes firmados con la misma clave, el atacante conoce cada cadena en la posición mínima de las dos firmas, y el checksum ya no lo protege del todo @bruinderink2017. Eso es lo que medimos en la @prueba2.

== XMSS y LMS: muchas claves de un solo uso en un árbol

Para firmar muchas veces, Merkle @merkle1989 propuso generar $2^h$ claves de un solo uso y resumir todas sus claves públicas en un árbol de hashes binario. La raíz del árbol es la clave pública. Cada firma usa una hoja distinta e incluye el _camino de autenticación_: los $h$ nodos hermanos necesarios para recalcular la raíz.

XMSS (RFC 8391 @rfc8391) es un árbol de Merkle con hojas WOTS+, y LMS (RFC 8554 @rfc8554) es una variante equivalente. La SP 800-208 @sp800-208 del NIST los aprobó en 2020, pero con condiciones fuertes: la clave privada debe generarse y usarse *dentro de un módulo criptográfico de hardware* y no puede exportarse, precisamente para que no existan dos copias del estado.

== El estado y sus problemas

El firmante de XMSS guarda el índice $i$ de la siguiente hoja libre. Cada firma usa la hoja $i$ y luego hace $i <- i + 1$. Eso parece trivial, pero el RFC 10033 de 2026 @rfc10033, dedicado solo a este problema, enumera lo que exige en la práctica:

- *Atomicidad y durabilidad.* El nuevo índice debe quedar grabado *antes* de entregar la firma; si se corta la luz entre firmar y guardar, al reiniciar se repite el índice.
- *Nada de copias.* Restaurar una copia de seguridad, clonar una máquina virtual o hacer `fork` de un proceso duplica el estado.
- *Aislamiento.* Si varios procesos o servidores firman con la misma clave, deben coordinarse para no tomar el mismo índice.
- *Agotamiento.* Tras $2^h$ firmas la clave no sirve más y hay que emitir otra, con su certificado.

Para una autoridad raíz que firma pocas veces al año dentro de un HSM, todo esto es manejable. La duda es si lo es para millones de ciudadanos.

= SLH-DSA (FIPS 205)

SLH-DSA es la versión estandarizada de SPHINCS+ @sphincsplus. Su idea central es dejar que *el hash del mensaje elija la hoja*, en vez de un contador. Así no hay estado que guardar. Para que funcione hacen falta dos piezas:

- Un *hypertree*: $d$ capas de árboles XMSS de altura $h' = h \/ d$, donde cada árbol firma la raíz del de abajo. Con $h$ entre 63 y 68 hay unas $2^64$ hojas, tantas que la probabilidad de que dos mensajes caigan en la misma es despreciable, y aun así no hace falta generar el árbol completo.
- *FORS* (_Forest of Random Subsets_), una firma de _pocos_ usos en la base. Si dos mensajes llegan a la misma hoja, FORS aguanta que se firme más de una vez sin romperse de golpe.

La firma es la concatenación de un valor aleatorio $R$, la firma FORS y $d$ firmas XMSS. El estándar define doce conjuntos de parámetros: seis tamaños, cada uno con SHA-2 o SHAKE (@parametros). Las variantes «s» (_small_) dan firmas más cortas y firmar es más lento; las «f» (_fast_), al revés.

#figure(
  table(
    columns: 7, align: (left, center, center, center, center, center, right),
    table.header([*Conjunto*], [$n$], [$h$], [$d$], [$k$], [Nivel NIST], [*Firma (B)*]),
    ..costos.filter(r => r.esquema == "SLH-DSA").map(r => {
      let p = (
        "SHA2-128s": (16, 63, 7, 14, 1), "SHA2-128f": (16, 66, 22, 33, 1),
        "SHA2-192s": (24, 63, 7, 17, 3), "SHA2-192f": (24, 66, 22, 33, 3),
        "SHA2-256s": (32, 64, 8, 22, 5), "SHA2-256f": (32, 68, 17, 35, 5),
      ).at(r.parametro)
      ([SLH-DSA-#r.parametro], ..p.map(x => str(x)), num(r.firma_B))
    }).flatten(),
  ),
  caption: [Conjuntos de parámetros de SLH-DSA con SHA-2 (FIPS 205, tabla 2). La clave pública mide $2n$ bytes: 32 a 64 B.],
) <parametros>

Además, FIPS 205 añade una _cadena de contexto_ opcional que separa dominios de uso (una firma hecha para un contrato no sirve como firma de un correo), y la opción de firmar de forma determinista o _hedged_ (mezclando aleatoriedad fresca).

El precio de no tener estado es el tamaño: entre 7 856 y 49 856 bytes por firma, frente a unos 2,5 KB de XMSS y 64 B de Ed25519.

= Experimento <experimento>

== Pregunta e hipótesis

*Pregunta:* ¿se puede usar XMSS como firma digital de todos los ciudadanos de un país, o se degrada al llevarlo a esa escala?

*Hipótesis:* XMSS es más eficiente por firma, pero a escala ciudadana falla por razones operativas: generar claves para muchas firmas es caro, el estado se repite en situaciones cotidianas (copias de seguridad, clones, concurrencia) y, cuando se repite, la firma se puede falsificar. SLH-DSA evita los tres problemas a cambio de firmas más grandes.

== Implementación

El experimento está en la carpeta `firmador/` del repositorio y tiene dos partes:

- *XMSS* (`src/xmss.cpp`): implementación propia de XMSS-SHA2\_$h$\_256 según el RFC 8391 ($n = 32$, $w = 16$, 67 cadenas WOTS+), escrita en C++20 sobre SHA-256 de OpenSSL. Es didáctica: guarda el árbol completo en memoria en lugar de usar el algoritmo BDS y deriva las claves WOTS+ de una semilla, como la implementación de referencia. Cada firma se verifica con el algoritmo del RFC.
- *SLH-DSA*: la implementación de OpenSSL 3.5 @openssl35, a través de la misma interfaz `EVP` que usaba el firmador de la exposición.

El programa `firmador` ejecuta tres pruebas (`costos`, `reuso`, `estado`) y escribe sus resultados en CSV; el script `scripts/graficos.py` hace la cuarta (agotamiento) y las figuras. Las mediciones de este informe se tomaron en un procesador Intel Xeon de 2,3 GHz con 4 núcleos y 16 GB de RAM, compilando con GCC 13 en modo _Release_. Los tiempos absolutos cambian de una máquina a otra; lo que interesa son las proporciones.

== Prueba 1: costo de generar claves según cuántas firmas admiten

Una clave XMSS de altura $h$ admite $2^h$ firmas, y para publicar la clave pública hay que calcular la raíz, es decir, *generar todas las hojas*. El costo crece como $2^h$. La @costos-tabla muestra los resultados y la @fig-keygen los extrapola.

#figure(
  table(
    columns: 7, align: (left, left, right, right, right, right, right),
    table.header([*Esquema*], [*Parámetros*], [*Firmas máx.*], [*KeyGen*], [*Firmar*], [*Verificar*], [*Firma (B)*]),
    ..costos.map(r => (
      r.esquema, r.parametro,
      [$2^#r.firmas_max_log2$],
      if float(r.keygen_ms) >= 1000 [#num(float(r.keygen_ms) / 1000, dec: 1) s] else [#num(r.keygen_ms, dec: 1) ms],
      [#num(r.firma_ms, dec: 2) ms],
      [#num(r.verif_ms, dec: 2) ms],
      num(r.firma_B),
    )).flatten(),
  ),
  caption: [Costos medidos. XMSS: promedio de 50 firmas; SLH-DSA: promedio de 3 (variantes «s») o 10 (variantes «f») repeticiones.],
) <costos-tabla>

#figure(
  image("../firmador/figuras/keygen.svg", width: 88%),
  caption: [Tiempo de generar una clave XMSS según su altura, medido hasta $h = 20$ y extrapolado. La recta azul es SLH-DSA-SHA2-128s, que admite $2^64$ firmas.],
) <fig-keygen>

Los números confirman lo esperado. Firmar y verificar con XMSS cuesta lo mismo a cualquier altura (unos 0,12 ms), porque el árbol ya está calculado; lo que se dispara es generar la clave: cada dos niveles más, el tiempo se multiplica por cuatro. Una clave de $2^10$ firmas se genera en un cuarto de segundo, una de $2^16$ en 16 segundos y una de $2^20$ (un millón de firmas) en más de 4 minutos. Extrapolando, $2^30$ firmas costarían unos 3 días y $2^40$, casi 9 000 años.

SLH-DSA está en el extremo opuesto: genera su clave en 0,5 a 50 ms y admite $2^64$ firmas, pero firmar es mucho más caro (12 ms en la variante «128f» y 260 ms en «128s», frente a 0,12 ms de XMSS) y la firma es de 3 a 18 veces más grande. Verificar sigue siendo rápido en ambos casos.

Este es el primer dilema de XMSS a escala ciudadana: una clave con pocas firmas se agota pronto (prueba 4) y una con muchas es lenta de generar, sobre todo dentro de un chip como el del DNI electrónico, que es mucho más lento que un PC.

== Prueba 2: qué pasa cuando un índice se repite <prueba2>

=== Escenario: restaurar una copia de seguridad

Simulamos un caso cotidiano. Un dispositivo firma 100 documentos con una clave XMSS de altura 10. Después de la firma número 60 se hace una copia de seguridad nocturna. Más tarde falla el disco, se restaura la copia y el dispositivo sigue firmando: 40 documentos nuevos, que usan otra vez los índices 60 a 99.

Las 140 firmas verifican y #escenario.indices_repetidos índices quedaron usados dos veces. Después hicimos de atacante: con solo las firmas publicadas, buscamos el índice repetido más débil (el #escenario.indice_mas_debil, con un costo esperado de $2^#num(escenario.log2_intentos, dec: 1)$ hashes) y lanzamos la búsqueda en los 4 núcleos de la máquina. Tras #num(float(escenario.intentos_reales) / 1e9, dec: 1) mil millones de intentos y #calc.round(float(escenario.segundos) / 60) minutos encontramos una firma para el mensaje _«Yo, el titular de esta clave, cedo la propiedad de mi casa a M. Mallory.»_, que *el verificador de XMSS aceptó como válida*. El atacante nunca vio la clave privada.

#nota[Las 140 firmas son válidas y el verificador no tiene forma de notar que hubo un problema. Quien detecta la repetición es el atacante, que solo necesita ver las firmas publicadas.]

=== ¿Cuántas repeticiones hacen falta?

Para medirlo en general, repetimos 200 veces el experimento de firmar $q$ mensajes aleatorios con la misma hoja, con $q$ de 1 a 8. En cada caso calculamos de forma exacta, con un conteo por programación dinámica sobre el checksum, la probabilidad $p$ de que un intento del atacante (un valor de $r$ elegido por él) produzca un mensaje falsificable, y reportamos $log_2(1\/p)$: el número de hashes que necesita, en bits. Cuando ese costo era menor que $2^26$ hicimos además la falsificación real y la pasamos por el verificador.

#figure(
  table(
    columns: 5, align: (center, right, right, right, center),
    table.header([*Repeticiones*], [*Costo mediano*], [*10 % más fácil*], [*10 % más difícil*], [*Falsificaciones aceptadas*]),
    ..reuso.map(r => (
      r.repeticiones,
      if float(r.log2_intentos_mediana) > 200 [inalcanzable] else [$2^#num(r.log2_intentos_mediana, dec: 1)$],
      if float(r.log2_intentos_p10) > 200 [—] else [$2^#num(r.log2_intentos_p10, dec: 1)$],
      if float(r.log2_intentos_p90) > 200 [—] else [$2^#num(r.log2_intentos_p90, dec: 1)$],
      if int(r.falsif_intentadas) == 0 [—] else [#r.falsif_verificadas de #r.falsif_intentadas],
    )).flatten(),
  ),
  caption: [Costo de falsificar una firma XMSS según cuántas veces se usó el mismo índice (200 pruebas por fila).],
) <reuso-tabla>

#figure(
  image("../firmador/figuras/reuso.svg", width: 88%),
  caption: [Costo de falsificar según el número de firmas con el mismo índice. Las líneas punteadas indican qué se alcanza con distintos recursos.],
) <fig-reuso>

Con una sola firma por índice no hay forma práctica de falsificar: el atacante tendría que retroceder alguna cadena, es decir, invertir SHA-256. Con *dos* firmas el costo mediano baja a unos $2^59$ hashes, pero varía mucho: en el 10 % de los casos más fáciles queda por debajo de $2^37$, al alcance de un PC en unas horas. Por eso el escenario anterior fue tan efectivo: con 40 índices repetidos, el atacante simplemente elige el más débil. Con *tres* firmas el costo mediano es de unos $2^29$ hashes, y desde cuatro repeticiones la falsificación tarda milisegundos. Todas las falsificaciones que intentamos (5 por fila desde $q = 3$) fueron aceptadas por el verificador.

Estos resultados coinciden con el análisis teórico de Groot Bruinderink y Hülsing @bruinderink2017: WOTS+ no se rompe del todo con dos firmas, pero su seguridad cae de forma drástica, y con tres o más ya no queda casi nada.

=== Lo mismo con SLH-DSA

Repetimos el escenario de la copia de seguridad con SLH-DSA-SHA2-128f. Restaurar la copia no cambia nada, porque la clave privada no tiene ninguna parte que cambie al firmar: las 40 firmas nuevas son válidas y no hay índice que reutilizar. La hoja de cada firma la elige el hash del mensaje, y FORS tolera que dos mensajes caigan en la misma.

== Prueba 3: costo de mantener el estado

Medimos cuánto cuesta guardar el índice en disco antes de cada firma, que es lo que exige el RFC 10033, con una clave XMSS de altura 12. Comparamos tres modos: índice solo en memoria (rápido pero inseguro: un corte de luz lo pierde), escrito en un archivo, y escrito con `fsync` para obligar al sistema operativo a llevarlo al disco. También probamos cuatro hilos que comparten la clave y un contador sin bloqueo, como pasaría con varios servidores que firman a nombre de la misma entidad.

#figure(
  table(
    columns: 3, align: (left, right, right),
    table.header([*Modo*], [*ms por firma*], [*Firmas por segundo*]),
    ..estado.map(r => (r.modo, num(r.ms_por_firma, dec: 3), num(r.firmas_por_s))).flatten(),
  ),
  caption: [Costo de firmar según cómo se guarda el estado. Las dos últimas filas son SLH-DSA, que no guarda nada.],
) <estado-tabla>

Guardar el estado en un archivo casi no cuesta nada, y con `fsync` la firma pasa de 0,11 a 0,17 ms. Aun así, XMSS con estado seguro sigue siendo unas 70 veces más rápido que SLH-DSA-128f. *El costo del estado no es de rendimiento*: es de corrección. Basta que el índice no se lea y actualice de forma atómica para que la cosa falle: con cuatro hilos y un contador compartido sin bloqueo, #carrera.indices_repetidos de #carrera.firmas firmas (#calc.round(100 * int(carrera.indices_repetidos) / int(carrera.firmas)) %) salieron con un índice repetido. Ponerle un bloqueo lo arregla dentro de un proceso, pero entre varios servidores o dispositivos hace falta un servicio de coordinación, que es justo el tipo de pieza que el RFC 10033 considera frágil.

== Prueba 4: agotamiento de claves a escala de país

La última prueba es una simulación sin criptografía. Tomamos un país de unos 34 millones de habitantes, como el Perú, y cuatro perfiles de uso. Los volúmenes son *supuestos nuestros*, elegidos como órdenes de magnitud razonables, no estadísticas oficiales:

#figure(
  table(
    columns: 3, align: (left, right, right),
    table.header([*Perfil*], [*Firmas por año*], [*Cantidad supuesta*]),
    ..agot.filter(r => r.h == "10").map(r => (r.perfil, num(r.firmas_por_ano), num(r.cantidad))).flatten(),
  ),
  caption: [Perfiles de uso supuestos. Suponemos además una vigencia de 4 años por certificado.],
) <perfiles>

Para cada perfil y para alturas $h = 10$, 16 y 20 calculamos en cuántos días se agota la clave, cuántas claves nuevas habría que emitir al año en todo el país y cuánto tiempo de CPU costaría generarlas con los tiempos de la prueba 1.

#figure(
  image("../firmador/figuras/agotamiento.svg", width: 92%),
  caption: [Días hasta agotar una clave XMSS según el perfil de uso y la altura. La línea discontinua es la vigencia de 4 años del certificado; las barras que no la alcanzan obligan a reemitir claves.],
) <fig-agot>

#figure(
  table(
    
    columns: (1fr, auto, auto, auto, auto), align: (left, center, right, right, right),
    table.header([*Perfil*], [$h$], [*Días hasta agotar*], [*Claves en 4 años*], [*CPU del país al año*]),
    ..agot.map(r => (
      r.perfil, r.h, num(r.dias_hasta_agotar, dec: 1), num(r.claves_por_vigencia),
      [#num(r.cpu_horas_por_ano) h],
    )).flatten(),
  ),
  caption: [Agotamiento de claves XMSS. «Claves en 4 años» es cuántas claves necesita una persona durante la vigencia del certificado. La última columna es el tiempo de CPU para generar todas las claves que el país emite al año en ese perfil, con los tiempos de la @costos-tabla.],
) <agot-tabla>

Para el ciudadano común, cualquier altura alcanza: con 30 firmas al año, incluso una clave de $2^10$ dura décadas. El problema aparece en los perfiles de alto volumen. Un notario con una clave de $2^10$ la agota en 5 días, y el sistema automático de una entidad en un par de horas; con $2^16$, el notario dura menos de un año y el sistema, 3 días. Solo $2^20$ cubre a casi todos, y aun así un sistema automático necesitaría unas siete claves al año.

La salida natural sería dar a todos claves de $2^20$, pero entonces cada emisión tarda más de 4 minutos en nuestro PC, y como el país renueva unos 6,5 millones de certificados al año, solo generar claves costaría unas 470 000 horas de CPU anuales. Además, la clave privada no debería salir del dispositivo del ciudadano (la SP 800-208 prohíbe exportarla), así que el cálculo se haría en un chip mucho más lento. Con SLH-DSA el problema no existe: una sola clave por certificado, generada en milisegundos, que no se agota.

= Discusión <discusion>

== XMSS se degrada, y lo hace en silencio

La @degradacion resume cómo afecta cada problema medido a los servicios de seguridad de la @servicios-sec.

#figure(
  table(
    columns: (auto, 1fr, 1fr), align: (left, left, left),
    table.header([*Problema*], [*XMSS*], [*SLH-DSA*]),
    [Copia de seguridad o clon], [Repite índices. Con 3 o más repeticiones la falsificación es inmediata; con 2, cuesta horas o días de cómputo. Se pierden autenticación y no repudio.], [Sin efecto: no hay estado.],
    [Varios dispositivos o servidores], [Necesitan coordinación estricta; sin ella, una de cada cuatro firmas repitió índice en nuestra prueba.], [Cada uno firma de forma independiente.],
    [Firmar mucho], [La clave se agota y hay que reemitir certificado. Una clave más alta tarda exponencialmente más en generarse.], [$2^64$ firmas por clave: no se agota en la práctica.],
    [Detectar el problema], [El verificador no puede notarlo; las firmas repetidas son todas válidas.], [No aplica.],
    [Tamaño y velocidad], [Firma de ~2,5 KB y muy rápida.], [Firma de 7,8 a 50 KB; firmar es de 100 a 4 000 veces más lento.],
  ),
  caption: [Cómo se degrada cada esquema ante los problemas medidos.],
) <degradacion>

Lo más preocupante no es que XMSS falle, sino *cómo* falla. Una firma ECDSA con un nonce repetido al menos deja una huella que se puede buscar. En XMSS las firmas con índice repetido son todas válidas, y la falsificación también lo es. Para un sistema legal basado en el no repudio esto es especialmente malo: si se sabe que el estado se repitió, cualquier firma con ese índice queda en duda, *incluidas las legítimas*, y el ciudadano puede repudiarlas con fundamento.

Un ciudadano no es un HSM. Usa su firma desde el DNI, desde el celular, desde la computadora del trabajo; hace copias de seguridad, cambia de teléfono y restaura respaldos sin pensar en ello. La SP 800-208 resuelve el problema prohibiendo exportar la clave y exigiendo hardware dedicado, y el RFC 10033 propone reservar intervalos de índices, sectorizar el árbol o encadenar árboles entre dispositivos. Todo eso funciona para una autoridad de certificación con personal entrenado y procedimientos, pero traslada al ciudadano, o a quien le emite la firma, una carga que no puede asumir de forma confiable para 34 millones de personas.

== Cuándo sí conviene XMSS o LMS

Las firmas con estado no son una mala idea en general. Tienen sentido cuando hay *pocos firmantes, pocas firmas y hardware controlado*: firmar el firmware de un dispositivo, firmar certificados desde una autoridad raíz que vive fuera de línea, o firmar actualizaciones de software. En esos casos sus firmas pequeñas y rápidas son una ventaja real, y por eso se recomiendan justamente para firmar firmware (la NSA, por ejemplo, las exige para ese uso en su guía CNSA 2.0).

== Limitaciones del experimento

- Nuestra implementación de XMSS es didáctica. Una implementación optimizada (con BDS, vectorización y varios núcleos) generaría claves más rápido, pero el crecimiento seguiría siendo $2^h$. XMSS#super[MT] (varias capas) reduce el costo de generar claves, pero no elimina el estado.
- Los costos de la prueba 2 son exactos para nuestra implementación; el atacante real podría usar GPU o hardware dedicado, lo que solo hace más fácil la falsificación.
- En la prueba 3 el `fsync` se midió en una máquina virtual; en un disco o en una tarjeta inteligente real puede costar bastante más.
- Los perfiles de uso de la prueba 4 son supuestos. Cambiar los números cambia los días exactos, pero no la conclusión: cualquier perfil de alto volumen agota claves pequeñas en días, y las claves grandes son caras de generar.

= Conclusiones

Las firmas digitales nacieron para dar autenticación, integridad y no repudio, y durante treinta años se apoyaron en problemas matemáticos (factorización y logaritmo discreto) que el cómputo cuántico rompe. Las firmas basadas en hash son la alternativa más conservadora porque solo dependen de una función como SHA-256.

El experimento confirma la hipótesis. XMSS es entre 100 y 4 000 veces más rápido que SLH-DSA para firmar y su firma es tres veces más chica que la más pequeña de SLH-DSA, pero a escala ciudadana se degrada por tres lados: generar claves que duren cuesta exponencialmente más, el estado se repite en situaciones cotidianas como restaurar una copia de seguridad, y una repetición basta para fabricar firmas falsas que el verificador acepta. Lo logramos en unos 20 minutos con un computador de cuatro núcleos.

SLH-DSA (FIPS 205) elimina el estado dejando que el hash del mensaje elija la hoja. El precio son firmas de 7,8 a 50 KB y firmar más lento, que para un ciudadano que firma unas decenas de documentos al año es irrelevante. Para la firma digital ciudadana, donde no se puede confiar en que millones de personas gestionen un contador sin error, la firma sin estado es la opción correcta.

#bibliography("refs.bib", title: "Referencias", style: "ieee")

#pagebreak(weak: true)
#heading(numbering: none)[Anexo: cómo reproducir el experimento]

Requisitos: CMake 3.20+, un compilador C++20 y OpenSSL 3.5 o superior (es la primera versión que incluye SLH-DSA). Para los gráficos, Python 3 con `matplotlib`; para este documento, Typst.

```
cd firmador
cmake -S . -B build
cmake --build build
build/firmador todo --hmax 20      # escribe resultados/*.csv (unos 15 min)
python scripts/graficos.py         # prueba 4 y figuras/*.svg
cd ..
typst compile --root . articulo/main.typ
```

Con `--hmax 16` la prueba de costos tarda menos de un minuto. La búsqueda de la falsificación del escenario usa todos los núcleos disponibles y su duración varía de una ejecución a otra, porque depende de qué tan débil resulte el índice repetido.
