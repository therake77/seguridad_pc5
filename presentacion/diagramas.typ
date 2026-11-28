// Diagramas de la presentación. Cada función devuelve contenido listo para colocar.
#import "@preview/cetz:0.3.4"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "datos.typ": *

// ---------- Paleta (compartida por todos los diagramas) ----------
#let c-naranja = rgb("#eb811b")
#let c-oscuro = blue.darken(50%)  // el azul del tema
#let c-gris = rgb("#8a8f98")
#let c-wots = rgb("#2b6cb0")
#let c-xmss = rgb("#0f8b8d")
#let c-ht = rgb("#6c4fb3")
#let c-fors = rgb("#2e9e6b")
#let c-rojo = rgb("#c0392b")
#let c-r = c-gris

#let mono(body) = text(font: ("Cascadia Mono", "DejaVu Sans Mono"), body)

// ---------- 1. Mapa de la charla (pirámide) ----------
// actual: none | "base" | "wots" | "xmss" | "ht" | "fors" | "slh"
#let mapa(actual: none, escala: 1) = {
  let pieza(clave, cuerpo, color, ancho) = {
    let activo = actual == clave
    let tenue = actual != none and not activo
    let relleno = if activo { c-naranja } else if tenue { color.lighten(80%) } else { color.lighten(15%) }
    let tinta = if tenue { color.darken(10%) } else { white }
    box(
      width: ancho * escala,
      height: 1.25em * escala,
      fill: relleno,
      radius: 3pt,
      stroke: if activo { 1.5pt + c-naranja.darken(20%) } else { none },
      align(center + horizon, text(fill: tinta, weight: if activo { "bold" } else { "medium" }, size: 0.8em * escala, cuerpo)),
    )
  }
  let fila(..xs) = box(stack(dir: ltr, spacing: 4pt * escala, ..xs.pos()))
  align(center, stack(
    dir: ttb,
    spacing: 4pt * escala,
    pieza("slh", [SLH-DSA], c-oscuro, 5cm),
    fila(pieza("ht", [Hypertree], c-ht, 4.3cm), pieza("fors", [FORS], c-fors, 4.3cm)),
    pieza("xmss", [XMSS], c-xmss, 11.5cm),
    pieza("wots", [WOTS+], c-wots, 14cm),
    pieza("base", [Hash tweakables · ADRS], c-gris, 16.5cm),
  ))
}

// Versión miniatura para la cabecera: solo barras, la pieza actual en naranja.
#let mapa-mini(actual) = {
  if actual == none { return }
  let barra(clave, ancho) = box(
    width: ancho, height: 2.5pt, radius: 1pt,
    fill: if actual == clave { c-naranja } else { c-oscuro.lighten(70%) },
  )
  grid(
    columns: 2.4cm, rows: (2.5pt,) * 5, row-gutter: 1.5pt, align: center + horizon,
    barra("slh", 0.75cm),
    barra("ht", 0.62cm) + h(2pt) + barra("fors", 0.62cm),
    barra("xmss", 1.65cm),
    barra("wots", 2.0cm),
    barra("base", 2.4cm),
  )
}

// ---------- 2. ADRS: 32 bytes ----------
#let adrs() = {
  let campo(nombre, bytes, color) = (
    grid.cell(fill: color.lighten(75%), align(center + horizon, text(size: 0.7em, weight: "medium", nombre))),
  )
  let campos = (
    ([layer], 4, c-ht),
    ([tree address], 12, c-xmss),
    ([type], 4, c-naranja),
    ([key pair], 4, c-wots),
    ([chain / tree height], 4, c-wots),
    ([hash / tree index], 4, c-wots),
  )
  grid(
    columns: campos.map(c => c.at(1) * 1fr),
    rows: (2.2em, 1.4em),
    stroke: 0.8pt + c-oscuro,
    ..campos.map(c => grid.cell(fill: c.at(2).lighten(75%), align(center + horizon, text(size: 0.68em, weight: "medium", c.at(0))))),
    ..campos.map(c => grid.cell(stroke: none, align(center + horizon, text(size: 0.6em, fill: c-gris, str(c.at(1)) + " B")))),
  )
}

// ---------- 4. Árbol XMSS con camino de autenticación ----------
// Etiquetas con la notación de Buchmann et al.: a_z (camino de autenticación) y p_z (lo que reconstruye el verificador).
#let xmss(hoja: 2, altura: 3) = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let dx = 1.5
  let dy = 1.25
  let pos(l, j) = (((j + 0.5) * calc.pow(2, l) - 0.5) * dx, l * dy)
  // Nodos en el camino (reconstruidos) y hermanos (camino de autenticación)
  let camino = range(altura + 1).map(l => calc.quo(hoja, calc.pow(2, l)))
  for l in range(altura + 1) {
    let n = calc.pow(2, altura - l)
    for j in range(n) {
      if l < altura {
        // aristas al padre
        line(pos(l, j), pos(l + 1, calc.quo(j, 2)), stroke: 0.6pt + c-gris)
      }
    }
  }
  for l in range(altura + 1) {
    let n = calc.pow(2, altura - l)
    for j in range(n) {
      let en-camino = camino.at(l) == j
      let hermano = l < altura and j == calc.rem-euclid(camino.at(l) + 1, 2) + 2 * calc.quo(camino.at(l), 2)
      let relleno = if l == 0 and en-camino { c-naranja } else if hermano { c-xmss } else if en-camino { c-naranja.lighten(70%) } else { white }
      if l == 0 {
        rect((pos(l, j).at(0) - 0.45, -0.3), (pos(l, j).at(0) + 0.45, 0.3), fill: relleno, stroke: 0.8pt + c-oscuro, radius: 2pt)
        content(pos(l, j), text(size: 0.55em, fill: if relleno == white { black } else { white }, $#j$))
        if hermano { content((pos(l, j).at(0), -0.4), anchor: "north", text(size: 0.55em, fill: c-xmss, weight: "bold")[$a_0$]) }
      } else {
        circle(pos(l, j), radius: 0.28, fill: relleno, stroke: if en-camino { (paint: c-naranja, thickness: 1.2pt, dash: "dashed") } else { 0.8pt + c-oscuro })
        if hermano or en-camino {
          content(pos(l, j), text(size: 0.5em, fill: if hermano { white } else { black }, if hermano { $a_#l$ } else { $p_#l$ }))
        }
      }
    }
  }
  content((pos(altura, 0).at(0) + 0.45, altura * dy), anchor: "west", text(size: 0.6em)[raíz candidata → ¿= PK?])
  content((pos(0, hoja).at(0), -0.4), anchor: "north", text(size: 0.55em, fill: c-naranja, weight: "bold")[$p_0$])
})

// L-tree de XMSS: árbol binario desequilibrado sobre los valores de la pk WOTS+.
// Un nodo sin pareja sube al nivel siguiente sin hashear (línea discontinua).
#let ltree(hojas: 5) = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let (dx, dy, r) = (0.9, 0.8, 0.2)
  let sube = (paint: c-naranja, dash: "dashed", thickness: 0.8pt)
  let nivel = range(hojas).map(i => i * dx)
  for x in nivel {
    circle((x, 0), radius: r, fill: c-wots.lighten(65%), stroke: 0.6pt + c-oscuro)
  }
  content(((hojas - 1) * dx / 2, -0.35), anchor: "north", text(size: 0.5em)[clave pública WOTS+])
  let y = 0
  while nivel.len() > 1 {
    let siguiente = ()
    for k in range(0, nivel.len(), step: 2) {
      if k + 1 < nivel.len() {
        let x = (nivel.at(k) + nivel.at(k + 1)) / 2
        line((nivel.at(k), y + r), (x, y + dy - r), stroke: 0.5pt + c-gris)
        line((nivel.at(k + 1), y + r), (x, y + dy - r), stroke: 0.5pt + c-gris)
        circle((x, y + dy), radius: r, fill: c-xmss.lighten(55%), stroke: 0.6pt + c-oscuro)
        siguiente.push(x)
      } else {
        let x = nivel.at(k)
        line((x, y + r), (x, y + dy - r), stroke: sube)
        circle((x, y + dy), radius: r, fill: white, stroke: sube)
        siguiente.push(x)
      }
    }
    nivel = siguiente
    y += dy
  }
  content((nivel.at(0) + r + 0.15, y), anchor: "west", text(size: 0.5em)[hoja del árbol XMSS])
})

// ---------- 5. Hypertree ----------
#let hypertree() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let tri(x, y, color, activo: false, w: 2.0, hh: 1.3) = {
    line((x - w / 2, y), (x + w / 2, y), (x, y + hh), close: true,
      fill: if activo { color.lighten(55%) } else { color.lighten(88%) },
      stroke: if activo { 1.2pt + color } else { 0.6pt + color.lighten(40%) })
  }
  let xs = (0, 2.5, 5.0, 7.5)
  let act = 2.5
  // capa 0
  for x in xs { tri(x, 0, c-ht, activo: x == act) }
  content((8.8, 0.65), anchor: "west", text(size: 0.6em)[capa 0])
  // capa 1
  for x in (act, 7.5) { tri(x, 2.3, c-ht, activo: x == act) }
  content((8.8, 2.95), anchor: "west", text(size: 0.6em)[capa 1])
  content((act, 4.25), text(size: 1em)[$dots.v$])
  // capa superior
  tri(act, 5.0, c-naranja, activo: true)
  content((act, 6.55), anchor: "south", text(size: 0.6em, weight: "bold")[`PK.root`])
  content((8.8, 5.65), anchor: "west", text(size: 0.6em)[capa $d - 1$])
  // flechas raíz → hoja superior
  line((act, 1.3), (act + 0.35, 2.3), stroke: 1pt + c-naranja, mark: (end: ">", fill: c-naranja))
  content((act + 0.55, 1.75), anchor: "west", text(size: 0.5em, fill: c-naranja)[raíz firmada por una hoja WOTS+])
  line((act, 3.6), (act - 0.3, 3.95), stroke: 1pt + c-naranja)
  line((act + 0.3, 4.6), (act + 0.3, 5.0), stroke: 1pt + c-naranja, mark: (end: ">", fill: c-naranja))
  // FORS en la base
  rect((act - 0.3 - 0.75, -1.65), (act - 0.3 + 0.75, -1.05), fill: c-fors.lighten(30%), stroke: none, radius: 2pt)
  content((act - 0.3, -1.35), text(size: 0.6em, fill: white, weight: "bold")[PK#sub[FORS]])
  line((act - 0.3, -1.05), (act - 0.3, 0), stroke: 1pt + c-fors, mark: (end: ">", fill: c-fors))
  content((act + 0.95, -1.35), anchor: "west", text(size: 0.55em)[`idx_tree`: árbol · `idx_leaf`: hoja])
})

// ---------- 6. FORS ----------
#let fors(k-vis: 5, a-vis: 3, hojas: (5, 1, 6, 3, 2)) = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let n = calc.pow(2, a-vis)
  let ancho = 3.0
  let sep = 0.7
  let hh = 2.0
  for t in range(k-vis) {
    let x0 = t * (ancho + sep)
    let cx = x0 + ancho / 2
    line((x0, 0), (x0 + ancho, 0), (cx, hh), close: true, fill: c-fors.lighten(88%), stroke: 0.7pt + c-fors)
    for j in range(n) {
      let x = x0 + (j + 0.5) * ancho / n
      let sel = j == hojas.at(t)
      circle((x, 0), radius: 0.11, fill: if sel { c-naranja } else { white }, stroke: 0.5pt + c-oscuro)
      if sel {
        line((x, 0.11), (cx, hh), stroke: (paint: c-naranja, thickness: 1pt, dash: "dashed"))
        // índice en el digest
        rect((x0 + 0.5, -1.4), (x0 + ancho - 0.5, -0.85), fill: c-gris.lighten(70%), stroke: 0.5pt + c-gris)
        content((x0 + ancho / 2, -1.125), text(size: 0.5em, mono(str(j))))
        line((x0 + ancho / 2, -0.85), (x, -0.13), stroke: 0.6pt + c-gris, mark: (end: ">", fill: c-gris))
      }
    }
    circle((cx, hh), radius: 0.12, fill: c-fors, stroke: none)
    line((cx, hh + 0.12), ((k-vis * (ancho + sep) - sep) / 2, hh + 1.0), stroke: 0.5pt + c-fors)
  }
  let total = k-vis * (ancho + sep) - sep
  rect((total / 2 - 2.2, hh + 1.0), (total / 2 + 2.2, hh + 1.6), fill: c-fors, stroke: none, radius: 2pt)
  content((total / 2, hh + 1.3), text(size: 0.55em, fill: white, weight: "bold")[$T_k$(raíces) = PK#sub[FORS]])
  content((total + 0.2, -1.125), anchor: "west", text(size: 0.55em)[`md`: $k$ índices de $a$ bits])
})

// ---------- 7. Flujo de slh_sign_internal ----------
#let flujo-firma() = {
  set text(size: 0.62em)
  let caja(cuerpo, color: c-oscuro) = box(inset: 0pt, cuerpo)
  diagram(
    spacing: (1.6em, 1.7em),
    node-stroke: 0.8pt + c-oscuro,
    node-corner-radius: 3pt,
    node-inset: 7pt,
    edge-stroke: 0.8pt + c-oscuro,
    mark-scale: 70%,
    node((0, 0), [`SK.prf`, `opt_rand`, $M$], stroke: none),
    edge("-|>"),
    node((1, 0), [`PRF_msg`], fill: c-gris.lighten(75%)),
    edge("-|>"),
    node((2, 0), [$R$], fill: c-r.lighten(50%)),
    edge("-|>"),
    node((3, 0), [`H_msg`], fill: c-gris.lighten(75%)),
    edge("-|>"),
    node((4, 0), [`digest` ($m$ B)]),
    node((3, -0.75), [`PK.seed`, `PK.root`, $M$], stroke: none),
    edge((3, -0.75), (3, 0), "-|>"),
    // partición del digest
    edge((4, 0), (1, 1), "-|>", bend: 10deg),
    edge((4, 0), (4, 1), "-|>", stroke: 1.4pt + c-naranja, label: text(fill: c-naranja, weight: "bold")[el índice sale del mensaje], label-side: left),
    node((1, 1), [`md`], fill: c-fors.lighten(75%)),
    node((4, 1), [`idx_tree`, `idx_leaf`], fill: c-naranja.lighten(70%)),
    edge((1, 1), (1, 2), "-|>"),
    node((1, 2), [`fors_sign`], fill: c-fors.lighten(40%)),
    edge("-|>"),
    node((2.5, 2), [PK#sub[FORS]], fill: c-fors.lighten(75%)),
    edge("-|>"),
    node((4, 2), [`ht_sign`], fill: c-ht.lighten(50%)),
    edge((4, 1), (4, 2), "-|>"),
    edge((1, 2), (1, 3), "-|>"),
    edge((4, 2), (4, 3), "-|>"),
    node((1, 3), [SIG#sub[FORS]], fill: c-fors.lighten(75%)),
    node((4, 3), [SIG#sub[HT]], fill: c-ht.lighten(75%)),
    node((2.5, 3), [SIG $= R ‖$ SIG#sub[FORS] $‖$ SIG#sub[HT]], stroke: 1.2pt + c-naranja),
    edge((1, 3), (2.5, 3), "-|>"),
    edge((4, 3), (2.5, 3), "-|>"),
  )
}

// ---------- 8. Anatomía de la firma ----------
#let anatomia(nombre, ancho: 100%) = {
  let p = conjuntos.at(nombre)
  let t = tamanos(p)
  let wots = wots-len(p) * p.n
  let auth = p.hp * p.n
  let alto = 1.6em
  let seg(color, cuerpo, frac, borde: none) = grid.cell(
    fill: color, stroke: borde,
    align(center + horizon, text(size: 0.55em, fill: white, weight: "bold", cuerpo)),
  )
  // R no está a escala (sería 0,2 %)
  let r-w = 3%
  let cols = (r-w, (t.fors / (t.fors + t.ht)) * (100% - r-w), (t.ht / (t.fors + t.ht)) * (100% - r-w))
  block(width: ancho, {
    grid(
      columns: cols, rows: alto, stroke: 0.6pt + white,
      seg(c-r, [R], 0),
      seg(c-fors, [SIG#sub[FORS]], 0),
      // HT subdividido en d firmas XMSS; cada una = WOTS+ (len·n) + auth (h'·n)
      grid(
        columns: (1fr,) * p.d, rows: alto, stroke: 0.6pt + white,
        ..range(p.d).map(i => grid(
          columns: (wots * 1fr, auth * 1fr), rows: alto,
          grid.cell(fill: c-ht, []), grid.cell(fill: c-ht.lighten(45%), []),
        )),
      ),
    )
    v(0.3em)
    set text(size: 0.6em)
    let cuadro(c) = box(baseline: 10%, rect(width: 0.8em, height: 0.8em, fill: c))
    stack(dir: ltr, spacing: 1.6em,
      [#cuadro(c-r) $R$: #fmt(t.r) B],
      [#cuadro(c-fors) $k(1+a)n = #p.k dot #(1 + p.a) dot #p.n = #fmt(t.fors)$ B],
      [#cuadro(c-ht) $(h + d dot ell)n = (#p.h + #p.d dot #wots-len(p)) dot #p.n = #fmt(t.ht)$ B
        #text(fill: c-gris)[(#p.d × [WOTS+ #fmt(wots) B + camino #fmt(auth) B])]],
    )
  })
}
