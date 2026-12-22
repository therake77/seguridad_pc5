= La amenaza cuántica <cuantica>

El algoritmo de Shor rompe RSA, DSA, ECDSA y EdDSA mediante la transformada cuántica de Fourier. No existe todavía un computador cuántico capaz de ejecutarlo con claves reales, debido al problema del ruido y de la decoherencia de los qubits. 
Sin embargo el problema de las firmas es su vida útil. Una autoridad de certificación raíz puede durar 20 o 30 años, por lo que si en ese plazo aparece un computador cuántico con suficientes qubits para ejecutar el algoritmo, cualquiera podría fabricar firmas.

Por ese motivo el NIST estandarizó en agosto de 2024 ML-KEM (FIPS 203) para intercambio de claves y dos firmas: ML-DSA (FIPS 204), basada en retículos, y SLH-DSA (FIPS 205), basada solo en hash. 
Tener dos firmas con fundamentos distintos es intencional: si algún día se rompen los retículos, SLH-DSA no cae con ellos. 
En octubre de 2026 el NIST publicó la versión final del IR 8547 @ir8547, que pone fecha al fin de las firmas clásicas: quedan desaprobadas entre 2031 y 2035 y prohibidas desde el 31 de diciembre de 2035.
