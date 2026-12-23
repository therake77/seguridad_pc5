# XMSS frente a SLH-DSA

Este programa compara XMSS, una firma basada en hash con estado, con SLH-DSA (FIPS 205), que no tiene estado, y genera los datos del artículo de `articulo/`. 

Mide el costo de generar claves, firmar y verificar; lo que ocurre cuando un índice de XMSS se reutiliza, incluida una falsificación real que el verificador acepta; y el costo de guardar el estado. 

Requisitos:
- CMake 3.20 o superior, 
- un compilador C++20, 
- OpenSSL 3.5 o superior 
- Python 3 con matplotlib. 

Desde esta carpeta, los comandos de abajo compilan el programa, ejecutan las tres pruebas (los resultados quedan en `resultados/`) y dibujan las figuras en `figuras/`. La corrida tarda unos 5 minutos, más la búsqueda de la falsificación, que puede durar de unos segundos a unos 20 minutos.

```
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
build/firmador todo            # con Visual Studio: build/Release/firmador todo
python scripts/graficos.py
```
