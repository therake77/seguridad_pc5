#let res(nombre) = csv("/firmador/resultados/" + nombre, row-type: dictionary)
#let costos = res("costos.csv")
#let reuso = res("reuso.csv")
#let escenario = res("reuso_escenario.csv").first()
#let estado = res("estado.csv")
#let carrera = res("estado_carrera.csv").first()

#let num(x, dec: 0) = {
  let v = float(x)
  let entero = calc.floor(v)
  let s = str(int(entero))
  let out = ""
  let i = s.len()
  while i > 3 {
    out = "\u{202F}" + s.slice(i - 3, i) + out
    i -= 3
  }
  out = s.slice(0, i) + out
  if dec > 0 {
    let frac = calc.round(v - entero, digits: dec)
    let f = str(calc.round(frac * calc.pow(10, dec)))
    if int(f) >= calc.pow(10, dec) { return num(entero + 1, dec: dec) }
    while f.len() < dec { f = "0" + f }
    out += "," + f
  }
  out
}

#let nota(cuerpo) = block(
  width: 100%, inset: (left: 0.8em, y: 0.3em),
  stroke: (left: 0.8pt + black),
  emph(cuerpo),
)
