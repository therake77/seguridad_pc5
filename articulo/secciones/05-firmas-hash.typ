= Firmas basadas en hash <firmas-hash>

== Firmas de un solo uso

La idea más simple es de Lamport (1979) @lamport1979. La clave privada consta de pares de números aleatorios, uno para cada bit del mensaje, y la clave pública son sus hashes. 
Para firmar se revela, por cada bit, el número que corresponde a su valor. 
Verificar es hashear lo revelado y compararlo con la clave pública. Es seguro mientras el hash sea seguro, pero cada clave sirve para una sola firma, 
debido a que con dos firmas, el atacante ya conoce valores de ambos lados y puede combinarlos.

WOTS+ (Winternitz OTS+) @hulsing2013 reduce el tamaño usando _cadenas de hash_. El hash del mensaje se parte en dígitos de 4 bits ($w = 16$); para cada dígito $d$ hay una cadena que parte de un valor secreto y se hashea $w - 1 = 15$ veces, y la firma revela el valor en la posición $d$. Quien verifica avanza la cadena $15 - d$ pasos y debe llegar a la clave pública. Como avanzar una cadena es fácil pero retroceder no, el atacante podría tomar una firma y _subir_ dígitos. Para impedirlo se añade un _checksum_:

$ C = sum_(i=1)^(64) (w - 1 - d_i) $

que también se firma. Si el atacante sube un dígito del mensaje, el checksum anterior baja, y para bajarlo tendría que retroceder una cadena, lo cual es imposible por la función trampa usada, para un sólo mensaje firmado. 
Con dos mensajes firmados con la misma clave, el atacante conoce cada cadena en la posición mínima de las dos firmas, 
y el checksum ya no lo protege del todo @bruinderink2017. La @prueba2 mide este efecto.

== XMSS y LMS: muchas claves de un solo uso en un árbol

Para firmar muchas veces, Merkle @merkle1989 propuso generar $2^h$ claves de un solo uso y resumir todas sus claves públicas en un árbol de hashes binario. 
La raíz del árbol binario es la clave pública. Cada firma usa una hoja distinta y para validarlo, incluye el _camino de autenticación_, el cual consta de los $h$ nodos hermanos necesarios para recalcular la raíz.

XMSS (RFC 8391 @rfc8391) es un árbol de Merkle con hojas usando WOTS+, y LMS (RFC 8554 @rfc8554) es una variante equivalente. 
La SP 800-208 @sp800-208 del NIST los aprobó en 2020, pero con condiciones fuertes, como: 
- La clave privada debe generarse y usarse dentro de un módulo criptográfico de hardware 
- La clave privada no puede exportarse, precisamente para que no existan dos copias del estado.

== El estado en XMSS

El firmante de XMSS guarda el índice $i$ de la siguiente hoja libre. Cada firma usa la hoja $i$ y luego hace $i <- i + 1$. Aunque trivial, el RFC 10033 de 2026 @rfc10033, dedicado solo a este problema, enumera lo que exige en la práctica:

- *Atomicidad y durabilidad.* El nuevo índice debe quedar grabado _antes_ de entregar la firma; si se corta la luz entre firmar y guardar, al reiniciar se repite el índice.
- *Nada de copias.* Restaurar una copia de seguridad, clonar una máquina virtual o hacer `fork` de un proceso duplica el estado.
- *Aislamiento.* Si varios procesos o servidores firman con la misma clave, deben coordinarse para no tomar el mismo índice.
- *Agotamiento.* Tras $2^h$ firmas la clave no sirve más y hay que emitir otra, con su certificado.

Para una autoridad raíz que firma pocas veces al año, todo esto es manejable. La duda es si lo es para millones de documentos a firmar, como lo que ocurre
en autoridades certificadoras intermedias.
