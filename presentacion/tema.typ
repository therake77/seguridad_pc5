// Tema de Touying con el aspecto de diatypst (github.com/skriptum/Diatypst, MIT-0):
// título en azul, contador en la cabecera, pie con la línea de dos tonos y portadillas con la franja lateral.
#import "@preview/touying:0.6.1": *

#let azul = blue.darken(50%)
#let azul-bloque = azul.lighten(90%)
#let azul-cuerpo = azul.lighten(80%)
#let azul-cabecera = azul.lighten(65%)
#let azul-relleno = azul.lighten(50%)

#let slide(title: auto, config: (:), repeat: auto, setting: body => body, composer: auto, ..bodies) = touying-slide-wrapper(self => {
  let header(self) = {
    set align(top)
    pad(top: 0.9em, grid(
      columns: (1fr, auto), column-gutter: 1em, align: (left + horizon, right + horizon),
      text(size: 1.25em, weight: "bold", fill: azul, if title != auto { title } else { utils.display-current-heading(depth: self.slide-level) }),
      utils.call-or-display(self, self.store.header-right),
    ))
  }
  let footer(self) = {
    set align(bottom)
    set text(size: 0.6em)
    grid(
      columns: (1fr, 1fr),
      grid.cell(stroke: (top: 2pt + azul-relleno), inset: (top: 5pt, right: 6pt), align(right, smallcaps(self.store.footer-title))),
      grid.cell(stroke: (top: 2pt + azul-cuerpo), inset: (top: 5pt, left: 6pt), align(left, utils.call-or-display(self, self.store.footer))),
    )
  }
  self = utils.merge-dicts(self, config-page(header: header, footer: footer))
  let new-setting = body => {
    show: align.with(horizon)
    show: setting
    body
  }
  touying-slide(self: self, config: config, repeat: repeat, setting: new-setting, composer: composer, ..bodies)
})

#let title-slide(config: (:)) = touying-slide-wrapper(self => {
  self = utils.merge-dicts(self, config, config-common(freeze-slide-counter: true), config-page(margin: 0pt))
  let info = self.info
  touying-slide(self: self, {
    block(
      width: 100%, height: 60%, fill: azul, inset: (x: 1.1cm, y: 1em),
      align(bottom, text(size: 2em, weight: "bold", fill: white, info.title)),
    )
    block(width: 100%, height: 30%, inset: (x: 1.1cm), {
      if info.subtitle != none { text(size: 1.2em, weight: "bold", fill: azul, info.subtitle) }
      if info.date != none { block(spacing: 0.8em, utils.display-info-date(self)) }
      if info.author != none { align(left + bottom, info.author) }
    })
  })
})

// Portadilla: franja azul a la izquierda y, a la derecha, el número y el nombre de la sección.
// Lo que se pase en `extra` va debajo del título.
#let section-slide(config: (:), extra: none) = touying-slide-wrapper(self => {
  self = utils.merge-dicts(self, config, config-common(freeze-slide-counter: true), config-page(margin: 0pt))
  touying-slide(self: self, grid(
    columns: (1fr, 3fr), rows: 100%,
    grid.cell(fill: azul, []),
    pad(x: 1.2cm, align(horizon, {
      text(size: 1.5em, weight: "bold", fill: azul, {
        context query(heading.where(level: 1).before(here())).len()
        h(0.6em)
        utils.display-current-heading(level: 1, numbered: false)
      })
      if extra != none { v(0.8em); extra }
    })),
  ))
})

#let focus-slide(config: (:), body) = touying-slide-wrapper(self => {
  self = utils.merge-dicts(self, config, config-common(freeze-slide-counter: true), config-page(fill: azul, margin: 2em))
  set text(fill: white, size: 1.5em)
  touying-slide(self: self, align(horizon + center, body))
})

#let diatypst-theme(
  aspect-ratio: "16-9",
  header-right: none,
  footer: none,
  footer-title: none,
  ..args,
  body,
) = {
  show: touying-slides.with(
    config-page(
      paper: "presentation-" + aspect-ratio,
      fill: white,
      header-ascent: 0%,
      footer-descent: 30%,
      margin: (top: 3em, bottom: 1.6em, x: 1.1cm),
    ),
    config-common(slide-fn: slide, new-section-slide-fn: none, zero-margin-header: false, zero-margin-footer: false),
    config-colors(primary: azul, neutral-lightest: white, neutral-darkest: black),
    config-store(header-right: header-right, footer: footer, footer-title: footer-title),
    ..args,
  )

  set list(marker: (text(fill: azul)[•], text(fill: azul)[‣], text(fill: azul)[-]))
  set enum(numbering: n => text(fill: azul, strong[#n.]))
  set table(stroke: (x, y) => (
    top: if y == 0 { 0.8pt + black },
    bottom: if y == 0 { 0.8pt + black } else { 0.4pt + luma(200) },
  ))
  show table.cell.where(y: 0): set text(weight: "bold")
  show raw.where(block: false): box.with(fill: azul-bloque, inset: (x: 2pt), outset: (y: 2pt), radius: 1pt)
  show raw.where(block: true): block.with(fill: azul-bloque, inset: 0.8em, radius: 0.5em, width: 100%)
  show link: it => if type(it.dest) == str { underline(stroke: 0.5pt + azul, it) } else { it }

  body
}
