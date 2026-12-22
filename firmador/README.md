# Experimento: XMSS (con estado) frente a SLH-DSA (sin estado)

Pregunta: ¿sirve una firma con estado como XMSS para la firma digital de todos
los ciudadanos de un país? El programa mide cuatro cosas:

| Prueba | Qué mide | Dónde |
|---|---|---|
| 1. `costos` | keygen, firma, verificación y tamaño: XMSS por altura h vs los 6 conjuntos SLH-DSA-SHA2 | `firmador costos` → `resultados/costos.csv` |
| 2. `reuso` | restaurar una copia de seguridad repite índices; costo exacto de falsificar según cuántas firmas comparten índice, y falsificación real aceptada por el verificador | `firmador reuso` → `resultados/reuso*.csv` |
| 3. `estado` | costo de guardar el índice con y sin `fsync`; hilos con contador compartido sin bloqueo | `firmador estado` → `resultados/estado*.csv` |
| 4. agotamiento | días hasta agotar una clave por perfil de uso, claves y CPU a escala de país (supuestos en el script) | `python scripts/graficos.py` → `resultados/agotamiento.csv` |

`scripts/graficos.py` también genera las figuras del artículo en `figuras/`.

## Código

- `src/xmss.cpp`: XMSS-SHA2_h_256 (RFC 8391, n = 32, w = 16) propio, didáctico: árbol completo en memoria, sin BDS.
- `src/slh.cpp`: SLH-DSA a través de OpenSSL 3.5 (`EVP`), igual que el firmador de la exposición.
- `src/main.cpp`: las tres pruebas.

## Compilar y correr

Requisitos: CMake 3.20+, compilador C++20, OpenSSL 3.5+ (primera versión con SLH-DSA), Python 3 + matplotlib.

```
cmake -S . -B build          # compila en Release por defecto
cmake --build build
build/firmador todo --hmax 20   # ~10 min de costos + la falsificación del escenario (minutos a ~1 h)
python scripts/graficos.py
```

Opciones: `--out DIR`, `--hmin/--hmax` (alturas de XMSS), `--presupuesto N` (máx. 2^N intentos para la
falsificación del escenario; por defecto 34), `--firmas N` (prueba de estado).

Los resultados incluidos se tomaron en un Intel Xeon 2,3 GHz de 4 núcleos (Linux, GCC 13, OpenSSL 3.5.4).
La prueba `reuso` incluida se corrió con `--presupuesto 36`; su salida completa está en `resultados/salida_reuso.txt`.
