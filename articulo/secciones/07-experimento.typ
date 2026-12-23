#import "../comun.typ": *

= Experimento <experimento>

La siguiente experimentación tiene como propósito comprobar qué tan difícil es cumplir la condición de seguridad de XMSS que ningún índice se use dos veces en un servicio que firma un gran volumen de documentos con claves de larga duración, como una autoridad de certificación intermedia o una plataforma de firma electrónica. Compararemos los resultados con SLH-DSA.

Planteamos la siguiente hipótesis:

 _XMSS es más eficiente que SLH-DSA en cada firma, pero cuando el volumen de firmas es alto falla porque las claves que admiten muchas firmas son caras de generar, el estado se repite en situaciones cotidianas y una vez repetido, permite falsificar firmas. SLH-DSA evita estos problemas a cambio de firmas más grandes y más lentas de producir._

Para contrastarla diseñamos tres pruebas, cada una asociada a una parte de la hipótesis:

+ El costo de generar una clave según el número de firmas que admite;
+ El costo de falsificar una firma cuando un índice se reutiliza;
+ El costo de guardar el estado de forma segura, y lo que ocurre cuando varios procesos lo comparten.

== Metodología

=== Implementaciones

Para XMSS usamos una implementación propia de XMSS-SHA2\_$h$\_256 que sigue el RFC 8391 @rfc8391, con SHA-256 como función hash, $n = 32$ bytes, $w = 16$ y 67 cadenas WOTS+ por hoja. Esta implementación calcula el árbol completo y lo conserva en memoria al generar la clave, en lugar de usar un algoritmo de recorrido como BDS. Esto no altera el costo de generar la clave, que en cualquier caso exige calcular todas las hojas, pero abarata la firma, porque el camino de autenticación ya está calculado. Todas las firmas producidas en las pruebas se comprobaron con el algoritmo de verificación del RFC.

Para SLH-DSA usamos la implementación de OpenSSL @openssl35, que incluye el estándar desde la versión 3.5, con los seis conjuntos de parámetros basados en SHA-2 que define FIPS 205. Las mediciones se hicieron con OpenSSL 4.1.0, que también provee el SHA-256 de nuestra implementación de XMSS.

=== Entorno de medición

Las mediciones se hicieron en un computador de escritorio con un procesador AMD Ryzen 7 5700X (8 núcleos, 16 hilos), 32 GB de RAM y una unidad de estado sólido NVMe, con Windows 11 y el código compilado con Clang 22 en modo optimizado. En XMSS, la generación de claves se midió una vez por altura, y la firma y la verificación como el promedio de 50 operaciones. En SLH-DSA, cada operación se promedió sobre 10 repeticiones en las variantes rápidas («f») y sobre 3 en las pequeñas («s»), que son mucho más lentas.

== Prueba 1: costo de generar claves <prueba1>

Una clave XMSS de altura $h$ admite $2^h$ firmas. Para publicar la clave pública hay que calcular la raíz del árbol, lo que obliga a generar las $2^h$ hojas, así que el costo de generar la clave crece como $2^h$. Medimos ese costo para alturas pares entre 8 y 20 comparándolo con los seis conjuntos de parámetros de SLH-DSA (@costos-tabla). La @fig-keygen extrapola la tendencia a alturas mayores.

#figure(
  placement: auto, scope: "parent",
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
  placement: auto, scope: "parent",
  image("/firmador/figuras/keygen.svg", width: 78%),
  caption: [Tiempo de generar una clave XMSS según su altura, medido hasta $h = 20$ y extrapolado. La recta azul es SLH-DSA-SHA2-128s, que admite $2^64$ firmas.],
) <fig-keygen>

En XMSS, firmar y verificar cuesta lo mismo a cualquier altura, alrededor de 0,1 ms debido a que el árbol ya está calculado. Lo que crece sin embargo es la generación de la clave, en donde se observa que cada dos niveles adicionales, el tiempo se multiplica por cuatro. Extrapolando la tendencia obtenida, una clave de $2^30$ firmas tardaría unos 2 días y una de $2^40$, unos 5 años y medio usando XMSS.

El comportamiento de SLH-DSA es inverso, pues genera su clave en 0,2 a 21 ms y admite $2^64$ firmas, pero firmar se vuelve más caro, con 5 ms en SHA2-128f y 106 ms en SHA2-128s, frente a 0,1 ms en XMSS. Sus firmas, además, son de 3 a 18 veces más grandes. La verificación es rápida en ambos esquemas.

De aquí sale el primer dilema de XMSS cuando se firma mucho: una clave con pocas firmas se agota pronto y una con muchas es lenta de generar.

== Prueba 2: reutilización de índices <prueba2>

=== Modelo del atacante

El atacante solo ve firmas publicadas; no tiene acceso a la clave privada ni al dispositivo del firmante. Si un mismo índice aparece en $q$ firmas, el atacante conoce, para cada una de las 67 cadenas WOTS+ de esa hoja, el valor en la posición más baja que alguna de las firmas reveló. Desde ese punto puede avanzar la cadena cuanto quiera, de modo que puede firmar cualquier mensaje cuyos 67 dígitos (64 del resumen del mensaje y 3 del checksum) sean todos mayores o iguales que esos mínimos.

En XMSS, el resumen del mensaje depende también de un valor aleatorio $r$ que viaja dentro de la firma. Como el verificador no puede saber quién eligió $r$, el atacante prueba valores distintos, y cada uno es un intento independiente con una probabilidad $p$ de producir un resumen falsificable. El costo esperado del ataque es de $1\/p$ evaluaciones de hash.

=== Cálculo exacto de la probabilidad de falsificar <calculo-p>

Numeramos las 67 cadenas de la hoja reutilizada: las 64 primeras firman los dígitos del resumen del mensaje y las tres últimas, los del checksum. Cada una de las $q$ firmas observadas reveló un eslabón de cada cadena, en la posición que indicaba su dígito. Llamamos $m_i$ a la posición más baja revelada en la cadena $i$, es decir, al menor valor que tomó el dígito $i$ entre las $q$ firmas. El atacante conoce el eslabón $F^(m_i) (x_i)$ y, aplicando $F$, puede calcular cualquier eslabón posterior; los anteriores le son inaccesibles, porque obtenerlos exigiría invertir $F$.

Cada intento del atacante produce un resumen nuevo, con dígitos $d_1, dots, d_64$. A partir de ellos se calcula el checksum $C = sum_(i=1)^64 (w - 1 - d_i)$ de la @firmas-hash, que se firma con sus tres dígitos en base 16: $c_1 = floor(C \/ 256)$, $c_2 = floor(C \/ 16) mod 16$ y $c_3 = C mod 16$. Para firmar ese resumen, el atacante debe revelar en cada cadena el eslabón que indica el dígito correspondiente, y solo puede hacerlo si ese eslabón no está antes del que ya conoce. El intento tiene éxito, entonces, si se cumplen a la vez

$ d_i &>= m_i, quad 1 <= i <= 64, \
  c_j &>= m_(64 + j), quad 1 <= j <= 3. $

La primera línea exige que cada uno de los 64 dígitos del resumen caiga en una posición alcanzable de su cadena; la segunda, que también lo hagan los tres dígitos del checksum.

Para calcular la probabilidad de que esto ocurra, modelamos la función hash como un _oráculo aleatorio_: suponemos que, para cada valor de $r$, su salida es una secuencia de bits uniforme e independiente de las salidas anteriores. Es el modelo habitual para analizar esquemas basados en hash, el mismo que usan Groot Bruinderink y Hülsing @bruinderink2017, y no se conoce ningún sesgo de SHA-256 que lo contradiga. En este modelo, los dígitos $d_1, dots, d_64$ son independientes y uniformes en ${0, dots, w - 1}$, y cada intento es independiente de los demás.

Un dígito uniforme cumple $d_i >= m_i$ con probabilidad $(w - m_i) \/ w$, porque de los $w$ valores posibles hay $w - m_i$ permitidos: $m_i, m_i + 1, dots, w - 1$. Como los 64 dígitos del resumen son independientes, la probabilidad de que todos cumplan su condición es el producto de esos 64 factores. Sería tentador multiplicar también los tres factores del checksum, pero sus dígitos no son independientes de los del resumen: se calculan a partir de ellos, y cuanto más altos son los dígitos del resumen, más bajo resulta el checksum. Las dos líneas de la condición tiran en sentidos opuestos, y el producto de los 67 factores sobrestima $p$ por mucho.

Para tener en cuenta esa dependencia, procesamos los dígitos del resumen uno a uno y, en lugar de una sola probabilidad, llevamos la distribución completa del checksum acumulado. Sea $P_k (s)$ la probabilidad de que los $k$ primeros dígitos cumplan su condición y además aporten exactamente $s$ al checksum, es decir, que $sum_(i=1)^k (w - 1 - d_i) = s$. Antes de procesar ningún dígito el checksum acumulado vale 0, así que $P_0 (0) = 1$ y $P_0 (s) = 0$ para $s != 0$. Para $k = 1, dots, 64$,

$ P_k (s) = 1 / w sum_(v = m_k)^(w - 1) P_(k - 1) (s - (w - 1 - v)). $ <ec-recurrencia>

La suma recorre los valores permitidos para el dígito $k$, $v = m_k, dots, w - 1$, cada uno con probabilidad $1 \/ w$. Si el dígito vale $v$, aporta $w - 1 - v$ al checksum, de modo que, para llegar a $s$, los $k - 1$ dígitos anteriores debían sumar $s - (w - 1 - v)$. Al terminar, $P_64 (s)$ es la probabilidad de que todo el resumen sea alcanzable y su checksum valga exactamente $s$. Como el valor $s$ determina los tres dígitos del checksum, basta con quedarse con los valores de $s$ que también cumplen la segunda línea de la condición. Si $A$ es el conjunto de esos valores,

$ p = sum_(s in A) P_64 (s). $ <ec-p>

El checksum toma a lo sumo $64 dot 15 + 1 = 961$ valores, así que el cálculo requiere del orden de $64 dot 961 dot 16 approx 10^6$ operaciones y es instantáneo, mientras que enumerar los $16^64 = 2^256$ resúmenes posibles sería imposible. Además, da el valor exacto de $p$ incluso cuando es tan pequeño que ninguna simulación podría estimarlo.

=== Escenario: restaurar una copia de seguridad

La primera medición simula un caso cotidiano. Un dispositivo firma 100 documentos con una clave XMSS de altura 10. Después de la firma número 60 se hace una copia de seguridad nocturna. Más tarde falla el disco, se restaura la copia y el dispositivo sigue firmando: 40 documentos nuevos, que vuelven a usar los índices 60 a 99.

Las 140 firmas son válidas y #escenario.indices_repetidos índices quedaron usados dos veces. A partir de las firmas publicadas, el atacante calcula el costo de falsificar en cada índice repetido y elige el más débil: el #escenario.indice_mas_debil, con un costo esperado de $2^#num(escenario.log2_intentos, dec: 1)$ hashes. Repartiendo la búsqueda entre los #escenario.hilos hilos del procesador, tras #num(float(escenario.intentos_reales) / 1e6) millones de intentos y #num(escenario.segundos, dec: 1) segundos obtuvimos una firma para el mensaje _«Yo, el titular de esta clave, cedo la propiedad de mi casa a M. Mallory.»_, que el verificador de XMSS aceptó como válida. En ningún momento se usó la clave privada. El ataque tuvo algo de suerte, pues a la velocidad medida, el tiempo esperado era de unos #calc.round(calc.pow(2.0, float(escenario.log2_intentos)) * float(escenario.segundos) / float(escenario.intentos_reales)) segundos.

#nota[Las 140 firmas son válidas y el verificador no tiene forma de notar que hubo un problema. Quien detecta la repetición es el atacante, que solo necesita ver las firmas publicadas.]

=== Costo según el número de repeticiones

Para generalizar el resultado, firmamos $q$ mensajes aleatorios con la misma hoja, con $q$ entre 1 y 8, y repetimos cada caso 200 veces con mensajes distintos. En cada repetición calculamos $p$ de forma exacta con el método de la @calculo-p. Reportamos el costo como $log_2(1\/p)$, es decir, en bits. Cuando ese costo era inferior a 26 bits, ejecutamos además la falsificación y comprobamos que el verificador la aceptara.

#figure(
  placement: auto, scope: "parent",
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
  placement: auto, scope: "parent",
  image("/firmador/figuras/reuso.svg", width: 78%),
  caption: [Costo de falsificar según el número de firmas con el mismo índice. Las líneas punteadas indican qué se alcanza con distintos recursos.],
) <fig-reuso>

Con una sola firma por índice no hay forma práctica de falsificar: el atacante tendría que retroceder alguna cadena, lo que equivale a invertir SHA-256. Con dos firmas, el costo mediano baja a unos $2^61$ hashes, pero varía mucho de una prueba a otra: en el 10 % de los casos más favorables al atacante queda por debajo de $2^36$, al alcance de un computador de escritorio en menos de media hora. Con tres firmas, el costo mediano cae a unos $2^29$ hashes, y desde cuatro la falsificación tarda tan sólo milisegundos. Todas las falsificaciones intentadas (5 por fila desde $q = 3$) fueron aceptadas por el verificador.

=== El mismo escenario con SLH-DSA

Repetimos el escenario de la copia de seguridad con SLH-DSA-SHA2-128f. Restaurar la copia no tiene ningún efecto, porque la clave privada de SLH-DSA no cambia al firmar: las 40 firmas posteriores son válidas y no hay ningún índice que reutilizar. La hoja de cada firma la determina el hash del mensaje, y FORS tolera que dos mensajes caigan en la misma.

== Prueba 3: costo de mantener el estado <prueba3>

El RFC 10033 @rfc10033 exige guardar el índice en almacenamiento persistente antes de cada firma. Medimos el costo de esa exigencia con una clave XMSS de altura 12, firmando 1000 documentos en tres modos: con el índice solo en memoria, que es rápido pero inseguro porque un corte de luz lo pierde; escribiéndolo en un archivo; y escribiéndolo en un archivo y obligando al sistema operativo a llevarlo físicamente al disco (con la llamada _fsync_). Como referencia, medimos también el tiempo de firma de dos variantes de SLH-DSA, que no guardan nada.

Además medimos qué ocurre cuando varios firmantes comparten una clave. Cuatro hilos firman con la misma clave y leen y actualizan el índice sin ninguna sincronización, como harían varios servidores que firman a nombre de una misma entidad sin un mecanismo de coordinación.

#figure(
  table(
    columns: (1.5fr, 1fr, 1fr), align: (left, right, right),
    table.header([*Modo*], [*ms por firma*], [*Firmas por segundo*]),
    ..estado.map(r => (r.modo, num(r.ms_por_firma, dec: 3), num(r.firmas_por_s))).flatten(),
  ),
  caption: [Costo de firmar según cómo se guarda el estado. Las dos últimas filas son SLH-DSA, que no guarda nada.],
) <estado-tabla>

Escribir el índice en un archivo casi no añade costo, pero forzar la escritura en disco multiplica el tiempo de firma por treinta: pasa de 0,1 a 2,9 ms, y el rendimiento cae de unas 10 700 a 346 firmas por segundo. Con el estado guardado de forma segura, XMSS queda apenas 1,8 veces por delante de SLH-DSA-SHA2-128f, que no necesita guardar nada. El estado cuesta, por tanto, en rendimiento, y también en corrección: basta con que el índice no se lea y actualice de forma atómica para que el esquema falle. Con cuatro hilos y un contador compartido sin sincronización, #carrera.indices_repetidos de #carrera.firmas firmas (#calc.round(100 * int(carrera.indices_repetidos) / int(carrera.firmas)) %) salieron con un índice repetido. Un bloqueo resuelve el problema dentro de un proceso, pero entre varios servidores o dispositivos hace falta un servicio de coordinación, que es justamente el tipo de componente que el RFC 10033 considera frágil.
