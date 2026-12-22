#heading(numbering: none)[Anexo: cómo reproducir el experimento]

Requisitos: CMake 3.20+, un compilador C++20 y OpenSSL 3.5 o superior (es la primera versión que incluye SLH-DSA). Para los gráficos, Python 3 con `matplotlib`; para este documento, Typst.

```
cd firmador
cmake -S . -B build
cmake --build build
# escribe resultados/*.csv (unos 15 min)
build/firmador todo --hmax 20
# prueba 4 y figuras/*.svg
python scripts/graficos.py
cd ..
typst compile --root . articulo/main.typ
```

Con `--hmax 16` la prueba de costos tarda menos de un minuto. La búsqueda de la falsificación del escenario usa todos los núcleos disponibles y su duración varía de una ejecución a otra, porque depende de qué tan débil resulte el índice repetido.
