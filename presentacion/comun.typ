// Imports y utilidades compartidas por main.typ y por cada archivo de secciones/.
#import "@preview/touying:0.6.1": *
#import "tema.typ": *
#import "datos.typ": *
#import "diagramas.typ": *

// Recuadro para la idea clave de una diapositiva
#let idea(body) = block(
  fill: azul-bloque, stroke: (left: 3pt + azul-relleno),
  inset: 0.7em, width: 100%, body,
)
#let pequeno(body) = text(size: 0.75em, body)

// Operaciones de un esquema (generar claves, firmar, verificar) en columnas de igual altura.
// Cada operación es un par ([título], [cuerpo]).
#let pasos(color: c-wots, ..ops) = grid(
  columns: (1fr,) * ops.pos().len(), column-gutter: 0.8em, stroke: 0.8pt + color, inset: 0.6em, align: top + left,
  ..ops.pos().map(((titulo, cuerpo)) => {
    text(fill: color, weight: "bold", titulo)
    set text(size: 0.78em)
    cuerpo
  }),
)

// Marca qué pieza de la pirámide resalta la cabecera a partir de esta página.
#let marca(clave) = [#metadata(clave) <pieza>]

// Estimación por conteo de llamadas a F/H (w = 16; media de 7,5 pasos por cadena al verificar)
#let firma-hashes(p) = p.d * calc.pow(2, p.hp) * (wots-len(p) * 15 + 1) + p.k * calc.pow(2, p.a) * 2
#let verif-hashes(p) = p.d * (wots-len(p) * 7.5 + p.hp) + p.k * (1 + p.a)

// Portadilla. Con con-mapa: true muestra la pirámide (resaltar: pieza o none).
// sigue: pieza que marcará la cabecera en las diapositivas siguientes.
#let seccion(con-mapa: false, resaltar: none, sigue: none, nota: none) = section-slide(extra: {
  marca(sigue)
  if con-mapa { v(0.4em); mapa(actual: resaltar, escala: 0.75) }
  if nota != none { speaker-note(nota) }
})
