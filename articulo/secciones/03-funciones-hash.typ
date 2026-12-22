= SHA <hash>

Una función hash criptográfica toma un mensaje de cualquier tamaño y devuelve un resumen de tamaño fijo. Se le piden tres propiedades:

- *Resistencia a preimagen:* dado $y$, es difícil hallar $x$ con $H(x) = y$.
- *Resistencia a segunda preimagen:* dado $x$, es difícil hallar otro $x' != x$ con $H(x') = H(x)$.
- *Resistencia a colisiones:* es difícil hallar cualquier par $x != x'$ con $H(x) = H(x')$.

La familia SHA fue definida por el NIST. SHA-0 (1993) se retiró casi de inmediato y SHA-1 (1995) dominó durante dos décadas, hasta que en 2017 se publicó la primera colisión práctica, 
SHAttered @shattered, en donde logró obtener dos PDF distintos con el mismo SHA-1. Esto resulta grave para las firmas digitales, porque una firma sobre el primer PDF verifica también sobre el segundo. 
SHA-2 (SHA-224 a SHA-512, FIPS 180 @fips180-4) llegó en 2001 reemplazando a SHA-1 y convirtiéndose en el estándar hasta ahora; SHA-3 (FIPS 202 @fips202), 
con un diseño interno completamente distinto, se publicó en 2015 como respaldo.

En las firmas clásicas el hash es un componente más. En las firmas basadas en hash, en cambio, es el esquema completo: no hay ningún otro problema matemático detrás. 
Eso tiene una ventaja importante frente al cómputo cuántico. El algoritmo de Grover @grover1996, el cual acelera búsquedas no estructuradas, solo acelera en un factor cuadrático. 
La complejidad de buscar alguna colisión de SHA-256 baja de $2^256$ a unas $2^128$ operaciones, que sigue siendo infactible. 
Además, SLH-DSA no necesita resistencia a colisiones del hash (mezcla el mensaje con un valor aleatorio antes de firmar), solo resistencia a preimagen y a segunda preimagen, 
que son propiedades más fuertes y mejor estudiadas.