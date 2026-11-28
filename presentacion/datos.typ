// Datos de referencia de FIPS 205 (Tabla 2). Fuente única de todos los números
// de la presentación: las tablas y diagramas se generan desde aquí.

#let conjuntos = (
  "128s": (n: 16, h: 63, d: 7,  hp: 9, a: 12, k: 14, m: 30, nivel: 1, firma: 7856),
  "128f": (n: 16, h: 66, d: 22, hp: 3, a: 6,  k: 33, m: 34, nivel: 1, firma: 17088),
  "192s": (n: 24, h: 63, d: 7,  hp: 9, a: 14, k: 17, m: 39, nivel: 3, firma: 16224),
  "192f": (n: 24, h: 66, d: 22, hp: 3, a: 8,  k: 33, m: 42, nivel: 3, firma: 35664),
  "256s": (n: 32, h: 64, d: 8,  hp: 8, a: 14, k: 22, m: 47, nivel: 5, firma: 29792),
  "256f": (n: 32, h: 68, d: 17, hp: 4, a: 9,  k: 35, m: 49, nivel: 5, firma: 49856),
)

// len = len1 + len2 = 2n + 3   (lg_w = 4)
#let wots-len(p) = 2 * p.n + 3
#let pk-bytes(p) = 2 * p.n
#let sk-bytes(p) = 4 * p.n

// |SIG| = n + k(1+a)·n + (h + d·len)·n
#let tamanos(p) = {
  let r = p.n
  let fors = p.k * (1 + p.a) * p.n
  let ht = (p.h + p.d * wots-len(p)) * p.n
  (r: r, fors: fors, ht: ht, xmss: ht / p.d, total: r + fors + ht)
}

// La fórmula debe reproducir exactamente los seis tamaños oficiales.
#for (nombre, p) in conjuntos {
  assert.eq(tamanos(p).total, p.firma, message: "tamaño de firma de " + nombre)
  assert.eq(p.h, p.d * p.hp, message: "h = d·h' en " + nombre)
}

// Comparación con esquemas clásicos (bytes).
#let clasicos = (
  ("RSA-2048", 1060, 256, 256),
  ("Ed25519", 32, 32, 64),
)

// Formato de números con espacio fino como separador de miles: 7 856.
#let fmt(x) = {
  let s = str(x)
  let out = ""
  let i = s.len()
  while i > 3 {
    out = "\u{202F}" + s.slice(i - 3, i) + out
    i -= 3
  }
  s.slice(0, i) + out
}

// Decimal con coma: 2.9 → 2,9
#let dec(x) = str(x).replace(".", ",")
