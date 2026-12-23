#heading(numbering: none)[Anexo: cómo reproducir el experimento]

Requisitos: CMake 3.20 o superior, un compilador C++20 y OpenSSL 3.5 o superior, la primera versión que incluye SLH-DSA. Para las figuras hace falta Python 3 con `matplotlib`, y para compilar este documento, Typst. Desde la raíz del repositorio:

```
cd firmador
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
# las tres pruebas; escribe resultados/*.csv
build/firmador todo
# figuras/*.svg
python scripts/graficos.py
cd ..
typst compile --root . articulo/main.typ
```

Con el generador de Visual Studio, el ejecutable queda en `build/Release/firmador`. La corrida completa tarda unos 5 minutos en la máquina descrita en la @experimento, más la búsqueda de la falsificación del escenario, que usa todos los núcleos disponibles y dura entre unos segundos y unos 20 minutos, según qué tan débil resulte el índice repetido. Como las claves y los mensajes son aleatorios, los costos de la prueba 2 cambian de una ejecución a otra, y los tiempos dependen de la máquina.
