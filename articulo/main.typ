// Artículo: firmas con estado (XMSS) frente a firmas sin estado (SLH-DSA, FIPS 205).
//
// Compilar desde la raíz del repositorio (el artículo lee los CSV y figuras del experimento):
//   typst compile --root . articulo/main.typ
//
// Las tablas del experimento se generan directamente desde firmador/resultados/*.csv,
// así que si se vuelve a correr el experimento basta con recompilar.
// El texto de cada sección está en articulo/secciones/.

#set document(
  title: [Una revisión del estándar SLH-DSA (FIPS 205) y evaluación experimental de los riesgos del estado en XMSS],
  author: "Jarem Villalobos",
)

// ------------------------------------------------------------------ estilo

#set page(
  paper: "us-letter",
  margin: 1in,
  columns: 2,
  numbering: "1",
)
#set columns(gutter: 3mm)
#set text(font: "New Computer Modern", size: 10pt, lang: "es")
#set par(justify: true, leading: 0.55em, spacing: 0.55em, first-line-indent: 1em)
#show raw: set text(font: "DejaVu Sans Mono")
#show raw.where(block: true): set block(inset: (left: 1em), spacing: 0.8em)

#set heading(numbering: "1.1", supplement: [sección])
#show heading: set block(above: 1.1em, below: 0.55em)
#show heading.where(level: 1): set text(size: 11pt, weight: "bold")
#show heading.where(level: 2): set text(size: 10pt, weight: "bold", style: "italic")
#show heading.where(level: 3): set text(size: 10pt, weight: "regular", style: "italic")

#set math.equation(numbering: "(1)")

#set figure(gap: 0.8em)
#show figure: set block(spacing: 1.2em)
#show figure.caption: set text(size: 8.5pt)
#set figure.caption(separator: [: ])
#show figure.where(kind: table): set figure.caption(position: top)
#set table(
  stroke: (x, y) => (
    top: if y == 0 { 0.8pt } else if y == 1 { 0.5pt } else { 0pt },
  ),
  inset: (x: 0.45em, y: 0.35em),
)
#show table: it => block(stroke: (bottom: 0.8pt), it)
#show table: set text(size: 8.5pt)
#show table: set par(justify: false)

#set enum(indent: 0.4em)
#set list(indent: 0.4em)

// ------------------------------------------------------------------ portada

#place(top + center, scope: "parent", float: true, clearance: 1.6em)[
  #set par(first-line-indent: 0em)
  #text(size: 14pt, weight: "bold")[Una revisión del estándar SLH-DSA (FIPS 205) y evaluación\ experimental de los riesgos del estado en XMSS]

  #v(0.3em)
  #set text(size: 12pt)
  Jarem Villalobos \
  _Facultad de Ciencias,_ \
  _Universidad Nacional de Ingeniería,_ \
  _Av. Túpac Amaru N° 210_ \
  #text(font: "DejaVu Sans Mono", size: 0.9em)[{jarem.villalobos.p}\@uni.pe]

  #v(1em)
  #set align(left)
  #set text(size: 10pt, weight: "bold")
  #set par(justify: true)
  _Resumen_— En este trabajo revisamos SLH-DSA, el esquema de firma digital basado en funciones hash que el NIST publicó en 2024 como FIPS 205. Primero presentamos el contexto: los servicios de seguridad de una firma digital, el papel de las funciones SHA y la razón por la que el algoritmo de Shor obliga a reemplazar RSA, DSA y ECDSA. Luego describimos la evolución de las firmas basadas en hash, desde las firmas de un solo uso de Lamport y WOTS+ hasta los árboles de Merkle de XMSS, y explicamos cómo SLH-DSA combina un hypertree con FORS para prescindir del estado, junto con sus conjuntos de parámetros. El estado es la principal limitación de XMSS y LMS: cada firma consume un índice que nunca debe repetirse. Para observar ese problema en la práctica, comparamos una implementación propia de XMSS con SLH-DSA de OpenSSL en el escenario de una firma digital para todos los ciudadanos de un país. Medimos el costo de generar claves, el efecto de reutilizar índices, el costo de mantener el estado y el agotamiento de claves según el perfil de uso. Tras restaurar una copia de seguridad, logramos falsificar una firma XMSS que el verificador aceptó. XMSS firma más rápido y con firmas más pequeñas, pero su seguridad depende de una disciplina operativa que no se puede exigir a millones de personas; SLH-DSA elimina ese riesgo a cambio de firmas de 7,8 a 50 KB.

  _Palabras clave_—SLH-DSA, FIPS 205, firmas basadas en hash, criptografía poscuántica, XMSS, gestión de estado, firma digital.
]

// ------------------------------------------------------------------ cuerpo

#include "secciones/01-introduccion.typ"
#include "secciones/02-firmas-digitales.typ"
#include "secciones/03-funciones-hash.typ"
#include "secciones/04-amenaza-cuantica.typ"
#include "secciones/05-firmas-hash.typ"
#include "secciones/06-slh-dsa.typ"
#include "secciones/07-experimento.typ"
#include "secciones/08-discusion.typ"
#include "secciones/09-conclusiones.typ"

#bibliography("refs.bib", title: "Referencias", style: "ieee")

#include "secciones/anexo.typ"
