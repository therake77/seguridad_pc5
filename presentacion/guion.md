# Guión: SLH-DSA (FIPS 205)

Charla de unos 20 minutos. Los números entre corchetes son los del contador de la esquina superior derecha. En cada diapositiva va primero **qué se ve**, después **qué decir** (en palabras sencillas, para leerlo en voz alta o adaptarlo) y, cuando hace falta, **si preguntan**.

La idea que atraviesa la charla, por si te pierdes en algún punto:

> SLH-DSA firma sin guardar ningún contador. Para eso deja que **el hash del mensaje elija la hoja** con la que se firma. Todo lo demás (FORS, el hypertree, el tamaño de 7,8 a 50 KB) es la consecuencia de esa decisión.

Reparto aproximado del tiempo: motivación 3 min, fundamentos 9 min, funciones internas 4 min, externas 2 min, parámetros y cierre 2 min.

---

## Apertura

### Portada
**Qué decir:** «Voy a hablar de SLH-DSA, el estándar de firma digital FIPS 205. Es una firma pensada para resistir computadores cuánticos y tiene una particularidad: su seguridad depende solo de una función hash».

### [1] Índice
**Qué decir:** «Primero, por qué hace falta. Luego construimos el esquema desde abajo: de la función hash a FORS. Después vemos cómo firma y verifica SLH-DSA, la API pública y, al final, los parámetros».

No te detengas: es una diapositiva de paso.

---

## 1. Motivación (≈ 3 min)

### [2] La amenaza del algoritmo de Shor
**Qué se ve:** una tabla con RSA, ECDSA/EdDSA, AES-128 y SHA-256 y qué les hace un computador cuántico.

**Qué decir:**
- «El algoritmo de Shor resuelve en tiempo polinomial la factorización y el logaritmo discreto. Eso rompe RSA, ECDSA y EdDSA, es decir, casi todas las firmas que usamos hoy».
- «Grover es menos grave: solo da una ventaja cuadrática en búsquedas. AES-128 baja a 2^64 de esfuerzo y SHA-256 a 2^128 para preimágenes. Se arregla duplicando tamaños».
- «Con cifrado existe el ataque *store now, decrypt later*: guardar tráfico hoy y descifrarlo mañana. Con firmas no pasa eso. El problema de las firmas es otro: **cuánto dura una clave**. Una autoridad de certificación raíz vive 20 o 30 años».

**Remate (recuadro):** «Una clave que se graba hoy en un dispositivo puede seguir en uso el día que exista el computador cuántico. Por eso la migración empieza ahora».

> Nota: Shor es conocido, no te alargues. Lo nuevo aquí es lo de cuánto duran las claves de firma.

### [3] Estándares NIST PQC, 2024
**Qué se ve:** FIPS 203 (ML-KEM), 204 (ML-DSA) y 205 (SLH-DSA, resaltado).

**Qué decir:**
- «El NIST abrió un concurso en 2016, eligió ganadores en 2022 y publicó tres estándares el 13 de agosto de 2024».
- «ML-KEM sirve para intercambiar claves. ML-DSA y SLH-DSA son firmas».
- «Hay dos firmas con suposiciones distintas **a propósito**. ML-DSA se basa en retículos. SLH-DSA, solo en una función hash. Si algún día alguien rompe los retículos, SLH-DSA no cae con ellos».
- «Falcon irá en otro estándar, FIPS 206, y en 2025 se eligió HQC como KEM de respaldo».

**Remate:** «ML-DSA es el de uso general. SLH-DSA es el respaldo conservador: más grande y más lento, pero se apoya solo en un hash».

### [4] La ventaja de una firma basada en hash
**Qué se ve:** una lista y una tabla con las propiedades que debe cumplir el hash.

**Qué decir:**
- «La suposición es mínima. No hay retículos, códigos ni isogenias, así que **no hay estructura algebraica** que un atacante pueda aprovechar».
- «Contra Grover basta con elegir bien el tamaño de salida: buscar una preimagen pasa de 2^(8n) a unos 2^(4n), así que se ajusta n».
- «Y si SHA-256 o SHAKE cayeran, caería casi toda la criptografía con ellos. No es un riesgo exclusivo de SLH-DSA».

**Tabla, en una frase cada fila:**
- *Preimagen*: dado un resultado del hash, no se puede encontrar qué lo produjo.
- *Segunda preimagen*: dado un mensaje, no se puede encontrar otro con el mismo hash.
- *PRF*: sin la clave, la salida parece aleatoria.
- *Colisiones*: **no hacen falta**. Como el mensaje se mezcla con un valor aleatorio antes de firmarse, el atacante no puede preparar de antemano dos mensajes que choquen.

### [5] SLH-DSA es *stateless*
**Qué se ve:** comparación con XMSS/LMS y un recuadro azul: «firmas de 7,8 a 50 KB».

**Qué decir:**
- «Ya existían firmas basadas en hash estandarizadas: XMSS y LMS. Son más pequeñas y más rápidas que SLH-DSA».
- «Pero tienen **estado**: cada firma gasta un índice, y si se repite un índice, el esquema se rompe».
- «Guardar ese estado bien es frágil en la práctica. Basta con restaurar una copia de seguridad o clonar una máquina virtual para que dos firmas usen el mismo índice».
- «SLH-DSA no tiene estado: admite hasta 2^64 firmas por clave sin llevar la cuenta de nada».

**Remate (recuadro azul):** «El precio de no tener estado son firmas de 7,8 a 50 KB. El resto de la charla explica cómo se consigue firmar sin contador y por qué cuesta tanto».

---

## 2. Fundamentos (≈ 9 min)

### Portadilla con la pirámide
**Qué se ve:** una pirámide. De abajo arriba: hash *tweakables* · ADRS → WOTS+ → XMSS → Hypertree y FORS → SLH-DSA.

**Qué decir:** «Esta pirámide es el mapa de la sección. Vamos de abajo hacia arriba y cada pieza se construye con la anterior. En la esquina de la cabecera hay una versión pequeña que marca en qué pieza estamos: si alguien se pierde, que mire ahí».

### [6] Hash *tweakables*
**Qué se ve:** la fórmula T(PK.seed, ADRS, M) y una tabla con las seis funciones.

**Qué decir:**
- «SLH-DSA no llama al hash a secas. Cada llamada recibe, además del mensaje, una semilla pública `PK.seed` y una dirección `ADRS`».
- «`PK.seed` distingue una clave de otra. `ADRS` dice en qué punto de la estructura estamos. Así, en la práctica, cada llamada es una función distinta».
- «¿Por qué? Una firma contiene millones de valores hash. Si todos usaran la misma función, un atacante podría intentar invertir *cualquiera* de ellos y su probabilidad de éxito se multiplicaría por el número de objetivos. Es el ataque multiobjetivo, y esto lo neutraliza».

**Tabla (no la leas entera):** hay una función para cada tarea. `PRF` genera los secretos; `PRF_msg` genera el aleatorizador R; `H_msg` resume el mensaje; `F` da un paso en una cadena; `H` calcula un nodo de árbol a partir de sus dos hijos; `T_ℓ` comprime muchos valores en uno.

**Si preguntan por SHA2 o SHAKE:** con SHAKE todo es SHAKE256. Con SHA2 se usa SHA-256 (y SHA-512 en los niveles 3 y 5 para algunas funciones), con la ADRS comprimida a 22 bytes, HMAC para `PRF_msg` y MGF1 para `H_msg`.

### [7] ADdReSs (ADRS)
**Qué se ve:** una barra de 32 bytes con los campos (capa, árbol, tipo, par de claves, cadena/altura, índice) y una tabla de tipos.

**Qué decir:**
- «La ADRS es la "dirección postal" de cada llamada al hash: en qué capa, en qué árbol, de qué tipo es y en qué posición».
- «Esto da **separación de dominios**: no hay dos llamadas con el mismo par (PK.seed, ADRS), así que un valor calculado en un sitio no sirve en otro».
- «Los dos últimos campos cambian de significado según el tipo, y se ponen a cero cuando cambia el tipo».

> Nota: no leas la tabla de tipos. Di que cada pieza de la pirámide tiene su tipo y que el detalle está en la §4.2 del estándar.

### [8] Lamport–Diffie (LD-OTS)
*(La esquina de la cabecera pasa a WOTS+.)*

**Qué se ve:** tres columnas (generación de claves, firma, verificación) y un ejemplo de ataque.

**Qué decir:**
- «Es la firma más simple que existe: **firmar es revelar**».
- «Por cada bit del hash del mensaje genero dos secretos, uno para el 0 y otro para el 1. La clave pública son los hashes de esos secretos».
- «Para firmar, por cada bit revelo el secreto que corresponde a su valor. Para verificar, se hashea cada secreto revelado y se compara con la clave pública».
- «La seguridad solo pide que f sea de un solo sentido».
- «Es caro en tamaño: con n = 16, la clave pública ocupa 4 096 B y la firma 2 048 B. Un valor de 16 bytes por cada bit firmado».

**Remate, con el ejemplo:** «Y solo sirve **una vez**. Si firmo 1011 y 1110 con la misma clave, los bits 2 y 0 salieron distintos en cada firma, así que el atacante conoce ya los dos secretos de esas posiciones. Con eso puede firmar 1010 y 1111, que yo nunca firmé».

### [9] Winternitz (W-OTS)
**Qué se ve:** las mismas tres columnas, ahora con cadenas.

**Qué decir:**
- «Winternitz reduce el tamaño. En vez de un secreto por bit, uno por dígito de 4 bits (w = 16)».
- «Cada secreto es el inicio de una **cadena**: aplico f una y otra vez. La clave pública es el final de cada cadena, después de 15 pasos».
- «Para firmar el dígito b, publico el valor que hay b pasos dentro de la cadena. El verificador da los pasos que faltan (15 − b) y debe llegar a la clave pública».
- «Con n = 16 son 32 dígitos de mensaje más 3 de *checksum*: 35 valores».

**Remate:** «Es tamaño a cambio de tiempo: 35 valores (560 B) en lugar de 128 (2 048 B), pero hasta 15 evaluaciones de f por valor».

### [10] Checksum
**Qué se ve:** tabla con un ejemplo: dígitos 6, 2 → falsificados 7, 2.

**Qué decir:**
- «Sin checksum hay un problema: si publiqué el valor en la posición b, cualquiera puede aplicar f una vez más y obtener una firma válida de b + 1. No necesita invertir nada».
- «El checksum suma lo que le falta a cada dígito para llegar a 15: c = Σ(15 − bᵢ), y también se firma».
- «Si el atacante sube un dígito, el checksum baja. Y firmar un checksum más bajo exige **retroceder** en una cadena, es decir, invertir f».

**Recorre la tabla:** «El mensaje tiene dígitos 6 y 2. El checksum vale 9 + 13 = 22, que en base 16 es 1, 6. Si el atacante sube el 6 a 7, el checksum baja a 21, que es 1, 5. Esa última cadena solo publicó f⁶(x), y para tener f⁵(x) habría que invertir f».

**Remate:** «El checksum convierte "puedo avanzar en la cadena" en "tendría que retroceder en otra"».

**Una sola vez:** con dos firmas, el atacante tiene el valor más bajo de cada cadena y puede firmar cualquier cosa por encima de ese valor en todas las cadenas.

> Nota: es la diapositiva clave del bloque. Si entiendes esta, entiendes WOTS+.

### [11] WOTS+: qué cambia
**Qué se ve:** tres fórmulas para un paso de cadena y una tabla W-OTS frente a WOTS+.

**Qué decir:**
- «WOTS+ mantiene todo lo anterior: cadenas, checksum y tres fases. Solo cambia cómo se da cada paso».
- «En W-OTS cada paso aplica la misma f. En WOTS+ cada paso es una función distinta: en el artículo original, con una máscara XOR; en FIPS 205, con la ADRS de esa cadena y ese paso».
- «Eso cambia lo que se le pide al hash. W-OTS necesita resistencia a colisiones, y contra colisiones existe el ataque del cumpleaños, así que hace falta el doble de bits. WOTS+ solo necesita segunda preimagen».
- «Consecuencia práctica: para 128 bits de seguridad bastan salidas de 128 bits (n = 16). Las firmas ocupan la mitad».
- «Además, la clave pública (35 valores) se comprime a un solo valor de n bytes con T_len».

**Si preguntan:** FIPS 205 solo estandarizó la variante *simple* de SPHINCS+, sin máscaras: PK.seed y ADRS hacen que cada llamada sea una función distinta.

### [12] Árbol de Merkle (MSS)
*(La esquina pasa a XMSS.)*

**Qué se ve:** las tres fases de un árbol de Merkle.

**Qué decir:**
- «Una firma de un solo uso no basta: queremos firmar muchas veces con una única clave pública».
- «Merkle, en 1979, generó 2^h' pares de un solo uso y los colgó como hojas de un árbol binario de hashes. Cada nodo es el hash de sus dos hijos. La clave pública es **la raíz**».
- «Para firmar con la hoja s, se da la firma de un solo uso, la clave pública de esa hoja y el **camino de autenticación**: el hermano de cada nodo entre la hoja y la raíz».
- «Para verificar, se comprueba la firma de un solo uso, se sube por el árbol con el camino y se compara con la raíz».

**Punto importante:** «Cada hoja solo puede firmar una vez, así que el firmante tiene que acordarse de qué hojas ha usado. Ese es **el estado**. En SLH-DSA, en cambio, la hoja la elegirá el hash del mensaje».

### [13] MSS: camino de autenticación
**Qué se ve:** un árbol de altura 3 con la hoja 2 marcada, su camino en naranja y los hermanos a₀, a₁, a₂.

**Qué decir:**
- «Señalo la hoja s = 2, que en binario es 010. Los hermanos a₀, a₁ y a₂ viajan en la firma».
- «En cada nivel, el bit de s dice de qué lado va el hermano. El bit 0 es 0: estamos a la izquierda, así que p₁ = g(p₀ ‖ a₀). El bit 1 es 1: estamos a la derecha, p₂ = g(a₁ ‖ p₁). El bit 2 es 0: p₃ = g(p₂ ‖ a₂)».
- «Si p₃ coincide con la raíz pública, la firma es válida. Son solo h' hashes».

**Remate:** «La verificación **reconstruye** una raíz candidata y la compara con la clave pública. Esta idea vuelve dos veces más: en el hypertree y en FORS».

### [14] XMSS: qué añade a MSS
**Qué se ve:** tabla MSS frente a XMSS y un dibujo de un L-tree.

**Qué decir:**
- «XMSS es un árbol de Merkle con WOTS+ en las hojas, estandarizado en el RFC 8391. Cada árbol del hypertree de SLH-DSA es un XMSS».
- «Hace con los nodos lo mismo que WOTS+ hizo con las cadenas: cada hash del árbol lleva una máscara (en FIPS 205, la posición del nodo). Así deja de necesitar resistencia a colisiones».
- «La firma no incluye la clave pública WOTS+: el verificador la recalcula a partir de la firma».
- «Las claves privadas se derivan de una semilla que avanza, lo que lo hace *forward secure*: si se filtra la clave actual, las firmas anteriores siguen siendo válidas».
- «El L-tree comprime la clave pública WOTS+ (35 valores) a una hoja, hasheando de dos en dos. FIPS 205 lo sustituye por un único hash T_len de todos los valores».

### [15] Hypertree
*(La esquina pasa a Hypertree.)*

**Qué se ve:** capas de árboles apiladas, de la capa 0 abajo a la capa d − 1 arriba con `PK.root`, y PK_FORS entrando por abajo.

**Qué decir:**
- «Para firmar 2^64 veces haría falta un árbol de altura ~64. Generar ese árbol es imposible: 2^63 hojas».
- «La solución es apilar: d capas de árboles XMSS pequeños, de altura h' = h/d. Cada árbol firma, con una de sus hojas WOTS+, la raíz de un árbol de la capa de abajo».
- «Abajo del todo, la capa 0 firma el mensaje. En SLH-DSA ese "mensaje" es la clave pública de FORS».
- «Sigue habiendo 2^h hojas en total, pero para generar la clave basta con el árbol de arriba. En 128s eso son 2^9 = 512 hojas en vez de 2^63».

**Índices:** `idx_tree` dice qué árbol de cada capa; `idx_leaf`, qué hoja del árbol de la capa 0. Al subir de capa, los h' bits bajos de `idx_tree` pasan a ser la hoja y el resto, el árbol.

### [16] Hypertree: las tres fases
**Qué decir:**
- «**Generar claves:** solo se construye el árbol de arriba; su raíz es `PK.root`. Los demás árboles no se guardan, se regeneran desde `SK.seed` cuando hacen falta».
- «**Firmar:** el árbol de la capa 0 firma M, se calcula su raíz, el árbol de encima la firma, y así hasta arriba. Cuesta d árboles completos, porque para dar el camino de autenticación hay que regenerar cada árbol entero».
- «**Verificar:** se empieza con M, en cada capa se reconstruye la raíz candidata con la firma de esa capa y, al final, **una sola comparación** con `PK.root`».

### [17] ¿Por qué FORS?
*(La esquina pasa a FORS.)*

**Qué se ve:** una lista y un recuadro verde con la probabilidad de falsificar.

**Qué decir:**
- «En SLH-DSA el hash del mensaje elige la hoja, y el mensaje lo elige el atacante».
- «Con hasta 2^64 firmas repartidas entre 2^h hojas, **varias firmas acabarán en la misma hoja**. Es inevitable».
- «WOTS+ es de un solo uso: si una hoja WOTS+ firmara dos mensajes distintos, filtraría información. Así que debajo del hypertree hace falta algo que aguante varios usos: una firma *few-time*. Esa es FORS».

**Recuadro:** «Tras r firmas con la misma clave FORS, cada árbol tiene como mucho r hojas reveladas. Para falsificar, los k índices tendrían que caer todos en hojas ya reveladas: probabilidad (r/2^a)^k. En 128s (a = 12, k = 14): con una firma, 2^−168; con ocho firmas sobre la misma clave, todavía 2^−126».

**Remate:** «De ahí el nombre: *Forest Of Random Subsets*».

### [18] FORS: las tres fases
**Qué decir:**
- «**Claves:** k árboles de Merkle de altura a, con 2^a secretos cada uno. La clave pública FORS es el hash de las k raíces. No se publica: la firma una hoja del hypertree».
- «**Firma:** el trozo `md` del digest se parte en k índices de a bits. En el árbol i se revela el secreto de la hoja idxᵢ y su camino de autenticación».
- «**Verificación:** en cada árbol se reconstruye la raíz y se calcula la clave pública FORS candidata. **No se compara con nada**: pasa al hypertree, que es quien la autentica».
- «Tamaño: en 128s son 2 912 B y en 128f, 3 696 B».

### [19] De HORS a FORS
**Qué se ve:** tabla con HORS (2002), HORST (SPHINCS, 2015) y FORS (SPHINCS+, 2019), y un dibujo de k árboles con una hoja marcada en cada uno.

**Qué decir:**
- «Las tres son firmas *few-time*: el digest elige un subconjunto de secretos y la firma los revela. Cambia cómo se organizan».
- «HORS tiene una clave pública enorme: t valores. HORST la comprime con un único árbol de Merkle, a cambio de añadir caminos a la firma».
- «FORS separa los secretos en k árboles, y el índice i solo elige hoja en el árbol i. En HORST, dos índices iguales revelaban un único secreto y la firma se debilitaba. En FORS eso no puede pasar».

---

## 3. SLH-DSA: funciones internas (≈ 4 min)

### Portadilla
La pirámide con la cima, SLH-DSA, resaltada: «Ya tenemos todas las piezas. Ahora las juntamos».

### [20] Las tres funciones internas
**Qué decir:**
- «Son las de la §9 del estándar. Reciben la aleatoriedad como parámetro, así que son deterministas y se pueden comprobar con los vectores oficiales».
- «**Keygen:** a partir de tres semillas (SK.seed, SK.prf, PK.seed) se calcula `PK.root`, la raíz del árbol de arriba. La clave privada ocupa 4n bytes (64 B con n = 16) y la pública 2n (32 B). Son claves diminutas».
- «**Firma:** la vemos en la siguiente».
- «**Verificación:** se comprueba la longitud, se recalcula el digest con el R que viene en la firma, se reconstruye la clave FORS y se acepta si el hypertree llega a `PK.root`».

### [21] Firma ★
**Qué se ve:** el diagrama de flujo completo. Es la diapositiva central de la charla.

> Ensáyala en voz alta. Es la única que no conviene improvisar.

**Qué decir, siguiendo las flechas:**
1. «Primero se calcula **R** con `PRF_msg` a partir de SK.prf, un valor opcional aleatorio y el mensaje. Es el aleatorizador, y como depende de un secreto, el atacante no lo controla».
2. «Luego, `H_msg` mezcla R, PK.seed, PK.root y el mensaje y da el **digest**. De aquí sale todo lo demás».
3. «El digest se parte en tres trozos: `md` para FORS, e `idx_tree` e `idx_leaf` para el hypertree. Fijaos en la flecha naranja: **el índice sale del mensaje**».
4. «FORS firma `md` con la clave FORS que cuelga de esa hoja».
5. «El hypertree firma la clave pública de FORS».
6. «La firma final es R, la firma FORS y la firma del hypertree, una detrás de otra».

**Remate:** «La hoja la elige el hash del mensaje. No hay contador, así que no hay estado que guardar. Por eso hace falta FORS abajo, que aguanta que dos firmas caigan en la misma hoja, y por eso la firma es tan grande».

### [22] El digest y sus índices
**Qué se ve:** tabla de bytes del digest: en 128s, 21 + 7 + 2 = 30 B; en 128f, 25 + 8 + 1 = 34 B.

**Qué decir:**
- «El digest tiene m bytes. `md` se lleva k·a bits, `idx_tree` h − h' bits e `idx_leaf` h' bits. Entre los dos índices eligen una de las 2^h hojas».
- «El verificador obtiene los mismos índices porque R viaja en la firma. **Nadie guarda el índice**».
- «Verificar es barato: unas 2 100 llamadas al hash en 128s, frente a unos 2 millones para firmar».

**Remate:** «El mismo patrón tres veces: FORS, XMSS y el hypertree **reconstruyen**. Solo se compara una vez, al final, contra `PK.root`».

### [23] Anatomía
**Qué se ve:** dos barras con la firma desglosada.

**Qué decir:**
- «128s: 16 B de R, 2 912 de FORS y 4 928 del hypertree: 7 856 B en total. El hypertree son 7 bloques iguales de 704 B: 560 de la firma WOTS+ y 144 del camino de autenticación».
- «128f: 16 + 3 696 + 13 376 = 17 088 B. Tiene 22 capas en lugar de 7, y cada capa trae su propia firma WOTS+».
- «La fórmula: |SIG| = n + k(1+a)n + (h + d·len)n».

**Demo:** abre una firma real con el firmador (`inspect doc.sig`) y señala los tres tramos.

---

## 4. SLH-DSA: funciones externas (≈ 2 min)

### [24] Las tres funciones externas
**Qué decir:**
- «Esto es la API pública, la §10 del estándar. Genera la aleatoriedad, añade el contexto y luego llama a las funciones internas».
- «**slh_keygen** saca las tres semillas de un generador aleatorio aprobado. Aquí la aleatoriedad es crítica: si el generador falla, la clave queda comprometida».
- «**slh_sign** acepta un contexto `ctx` de hasta 255 bytes y, opcionalmente, bytes aleatorios. Construye M' = 0x00 ‖ len(ctx) ‖ ctx ‖ M y lo firma».
- «**slh_verify** construye el mismo M'. Si el contexto no coincide, la firma no verifica».

### [25] Codificación del mensaje
**Qué decir:**
- «Hay dos variantes. La pura firma el mensaje entero con el prefijo 0x00. La pre-hash firma el hash del mensaje con el prefijo 0x01 y el identificador (OID) de la función de hash».
- «El contexto separa aplicaciones: una firma hecha para un uso no vale para otro. Por defecto está vacío».
- «El byte inicial impide que una firma pura se haga pasar por pre-hash, o al revés».
- «La pre-hash es útil cuando el mensaje es enorme o cuando firma un HSM que solo recibe el digest».

**Remate:** «OpenSSL documenta exactamente esta codificación, pero implementa solo la variante pura».

### [26] Determinista vs *hedged*
**Qué decir:**
- «En modo determinista, `opt_rand` vale PK.seed: el mismo mensaje da siempre la misma firma. Es útil para pruebas».
- «En modo *hedged*, el modo por defecto, `opt_rand` son n bytes aleatorios y dos firmas del mismo mensaje salen distintas».
- «*Hedged* protege contra ataques de canal lateral y de inyección de faltas que necesitan repetir exactamente el mismo cálculo».
- «Y si el generador aleatorio falla al firmar, no pasa nada grave: R sigue dependiendo de SK.prf, que es secreto. Solo se pierde esa protección extra».

---

## 5. SLH-DSA: parámetros (≈ 2 min)

### [27] Los 12 conjuntos
**Qué se ve:** 3 niveles × 2 hashes × 2 variantes = 12, y una tabla de 6 filas (los tamaños son iguales con SHA2 y con SHAKE).

**Qué decir:** «Hay tres ejes. Nivel de seguridad: 1, 3 o 5, equivalentes a buscar una clave AES-128, 192 o 256. Hash: SHA2 o SHAKE. Y *small* o *fast*. Eso da 12 combinaciones».

> No leas la tabla. Señala los tres ejes y déjala como referencia. Lo único que conviene destacar: las claves son siempre pequeñas (32 a 64 B la pública) y lo que cambia mucho es la firma, de 7 856 a 49 856 B.

### [28] *Small* frente a *fast*
**Qué se ve:** dos recuadros: 128s (d = 7, h' = 9) y 128f (d = 22, h' = 3).

**Qué decir:**
- «128s tiene pocas capas con árboles altos: para firmar hay que construir 7 árboles de 512 hojas. Firma de 7 856 B».
- «128f tiene muchas capas con árboles bajos: 22 árboles de 8 hojas. Firma de 17 088 B».
- «128f firma unas 21 veces más rápido. A cambio, **verifica más despacio**, unas 2,9 veces más hashes, porque tiene que recorrer 22 cadenas WOTS+ en lugar de 7».
- «Para tener una referencia: la firma más pequeña de SLH-DSA ocupa unas 31 veces lo que una de RSA-2048».

---

## Cierre

### Diapositiva final
**Qué decir (léelo tal cual):** «ML-DSA para el día a día. SLH-DSA para las firmas que tienen que seguir valiendo aunque algún día caigan los retículos».

Puedes cerrar enlazando con el principio: «Es más grande y más lento, pero no tiene estado y solo depende de que el hash sea bueno. Para una autoridad raíz que tiene que durar 30 años, ese es el compromiso que se busca».

### Fuentes (respaldo)
No se presenta. Déjala por si alguien pregunta de dónde sale algo.

---

## Chuleta de conceptos

| Término | En una frase |
|---|---|
| *Stateless* | No hay que guardar qué hojas se usaron: la hoja la elige el hash del mensaje. |
| WOTS+ | Firma de un solo uso con cadenas de hashes y checksum. |
| Checksum | Impide avanzar en una cadena para falsificar, porque obligaría a retroceder en otra. |
| Camino de autenticación | Los hermanos de cada nodo entre la hoja y la raíz; con ellos se reconstruye la raíz. |
| XMSS | Árbol de Merkle con hojas WOTS+. |
| Hypertree | Capas de árboles XMSS; cada uno firma la raíz del de abajo. |
| FORS | Firma *few-time* en la base: aguanta que varias firmas caigan en la misma hoja. |
| R | Aleatorizador; viaja en la firma para que el verificador recalcule el digest. |
| ADRS | Dirección de cada llamada al hash; hace que cada llamada sea una función distinta. |
| *small* / *fast* | Pocas capas altas (firma pequeña, lenta de firmar) frente a muchas capas bajas (firma grande, rápida de firmar). |
