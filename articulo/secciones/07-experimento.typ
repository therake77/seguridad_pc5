#import "../comun.typ": *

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

Una clave XMSS de altura $h$ admite $2^h$ firmas, y para publicar la clave pública hay que calcular la raíz, es decir, generar todas las hojas. El costo crece como $2^h$. La @costos-tabla muestra los resultados y la @fig-keygen los extrapola.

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

Los resultados coinciden con lo esperado. Firmar y verificar con XMSS cuesta lo mismo a cualquier altura (unos 0,12 ms), porque el árbol ya está calculado; lo que se dispara es generar la clave: cada dos niveles más, el tiempo se multiplica por cuatro. Una clave de $2^10$ firmas se genera en un cuarto de segundo, una de $2^16$ en 16 segundos y una de $2^20$ (un millón de firmas) en más de 4 minutos. Extrapolando, $2^30$ firmas costarían unos 3 días y $2^40$, casi 9 000 años.

SLH-DSA está en el extremo opuesto: genera su clave en 0,5 a 50 ms y admite $2^64$ firmas, pero firmar es mucho más caro (12 ms en la variante «128f» y 260 ms en «128s», frente a 0,12 ms de XMSS) y la firma es de 3 a 18 veces más grande. Verificar sigue siendo rápido en ambos casos.

Este es el primer dilema de XMSS a escala ciudadana: una clave con pocas firmas se agota pronto (prueba 4) y una con muchas es lenta de generar, sobre todo dentro de un chip como el del DNI electrónico, que es mucho más lento que un PC.

== Prueba 2: qué pasa cuando un índice se repite <prueba2>

=== Escenario: restaurar una copia de seguridad

Simulamos un caso cotidiano. Un dispositivo firma 100 documentos con una clave XMSS de altura 10. Después de la firma número 60 se hace una copia de seguridad nocturna. Más tarde falla el disco, se restaura la copia y el dispositivo sigue firmando: 40 documentos nuevos, que usan otra vez los índices 60 a 99.

Las 140 firmas verifican y #escenario.indices_repetidos índices quedaron usados dos veces. Luego asumimos el papel del atacante: con solo las firmas publicadas, buscamos el índice repetido más débil (el #escenario.indice_mas_debil, con un costo esperado de $2^#num(escenario.log2_intentos, dec: 1)$ hashes) y lanzamos la búsqueda en los 4 núcleos de la máquina. Tras #num(float(escenario.intentos_reales) / 1e9, dec: 1) mil millones de intentos y #calc.round(float(escenario.segundos) / 60) minutos encontramos una firma para el mensaje _«Yo, el titular de esta clave, cedo la propiedad de mi casa a M. Mallory.»_, que el verificador de XMSS aceptó como válida. El atacante nunca vio la clave privada.

#nota[Las 140 firmas son válidas y el verificador no tiene forma de notar que hubo un problema. Quien detecta la repetición es el atacante, que solo necesita ver las firmas publicadas.]

=== ¿Cuántas repeticiones hacen falta?

Para medirlo en general, repetimos 200 veces el experimento de firmar $q$ mensajes aleatorios con la misma hoja, con $q$ de 1 a 8. En cada caso calculamos de forma exacta, con un conteo por programación dinámica sobre el checksum, la probabilidad $p$ de que un intento del atacante (un valor de $r$ elegido por él) produzca un mensaje falsificable, y reportamos $log_2(1\/p)$: el número de hashes que necesita, en bits. Cuando ese costo era menor que $2^26$ hicimos además la falsificación real y la pasamos por el verificador.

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

Con una sola firma por índice no hay forma práctica de falsificar: el atacante tendría que retroceder alguna cadena, es decir, invertir SHA-256. Con dos firmas el costo mediano baja a unos $2^59$ hashes, pero varía mucho: en el 10 % de los casos más fáciles queda por debajo de $2^37$, al alcance de un PC en unas horas. Por eso el escenario anterior fue tan efectivo: con 40 índices repetidos, el atacante puede elegir el más débil. Con tres firmas el costo mediano es de unos $2^29$ hashes, y desde cuatro repeticiones la falsificación tarda milisegundos. Todas las falsificaciones que intentamos (5 por fila desde $q = 3$) fueron aceptadas por el verificador.

Estos resultados coinciden con el análisis teórico de Groot Bruinderink y Hülsing @bruinderink2017: WOTS+ no se rompe del todo con dos firmas, pero su seguridad cae de forma drástica, y con tres o más ya no queda casi nada.

=== Lo mismo con SLH-DSA

Repetimos el escenario de la copia de seguridad con SLH-DSA-SHA2-128f. Restaurar la copia no cambia nada, porque la clave privada no tiene ninguna parte que cambie al firmar: las 40 firmas nuevas son válidas y no hay índice que reutilizar. La hoja de cada firma la elige el hash del mensaje, y FORS tolera que dos mensajes caigan en la misma.

== Prueba 3: costo de mantener el estado

Medimos cuánto cuesta guardar el índice en disco antes de cada firma, que es lo que exige el RFC 10033, con una clave XMSS de altura 12. Comparamos tres modos: índice solo en memoria (rápido pero inseguro: un corte de luz lo pierde), escrito en un archivo, y escrito con `fsync` para obligar al sistema operativo a llevarlo al disco. También probamos cuatro hilos que comparten la clave y un contador sin bloqueo, como pasaría con varios servidores que firman a nombre de la misma entidad.

#figure(
  table(
    columns: (1.5fr, 1fr, 1fr), align: (left, right, right),
    table.header([*Modo*], [*ms por firma*], [*Firmas por segundo*]),
    ..estado.map(r => (r.modo, num(r.ms_por_firma, dec: 3), num(r.firmas_por_s))).flatten(),
  ),
  caption: [Costo de firmar según cómo se guarda el estado. Las dos últimas filas son SLH-DSA, que no guarda nada.],
) <estado-tabla>

Guardar el estado en un archivo casi no cuesta nada, y con `fsync` la firma pasa de 0,11 a 0,17 ms. Aun así, XMSS con estado seguro sigue siendo unas 70 veces más rápido que SLH-DSA-128f. El costo del estado, entonces, está en la corrección y no en el rendimiento. Basta con que el índice no se lea y actualice de forma atómica para que el esquema falle: con cuatro hilos y un contador compartido sin bloqueo, #carrera.indices_repetidos de #carrera.firmas firmas (#calc.round(100 * int(carrera.indices_repetidos) / int(carrera.firmas)) %) salieron con un índice repetido. Ponerle un bloqueo lo arregla dentro de un proceso, pero entre varios servidores o dispositivos hace falta un servicio de coordinación, que es precisamente el tipo de componente que el RFC 10033 considera frágil.

== Prueba 4: agotamiento de claves a escala de país

La última prueba es una simulación sin criptografía. Tomamos un país de unos 34 millones de habitantes, como el Perú, y cuatro perfiles de uso. Los volúmenes son _supuestos nuestros_, elegidos como órdenes de magnitud razonables, no estadísticas oficiales:

#figure(
  table(
    columns: (1.5fr, 1fr, 1fr), align: (left, right, right),
    table.header([*Perfil*], [*Firmas por año*], [*Cantidad supuesta*]),
    ..agot.filter(r => r.h == "10").map(r => (r.perfil, num(r.firmas_por_ano), num(r.cantidad))).flatten(),
  ),
  caption: [Perfiles de uso supuestos. Suponemos además una vigencia de 4 años por certificado.],
) <perfiles>

Para cada perfil y para alturas $h = 10$, 16 y 20 calculamos en cuántos días se agota la clave, cuántas claves nuevas habría que emitir al año en todo el país y cuánto tiempo de CPU costaría generarlas con los tiempos de la prueba 1.

#figure(
  placement: auto, scope: "parent",
  image("/firmador/figuras/agotamiento.svg", width: 78%),
  caption: [Días hasta agotar una clave XMSS según el perfil de uso y la altura. La línea discontinua es la vigencia de 4 años del certificado; las barras que no la alcanzan obligan a reemitir claves.],
) <fig-agot>

#figure(
  placement: auto, scope: "parent",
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
