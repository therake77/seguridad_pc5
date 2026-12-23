#import "../comun.typ": *

= SLH-DSA (FIPS 205) <slh>

SLH-DSA es la versión estandarizada de SPHINCS+ @sphincsplus. Su idea central es que el hash del mensaje, y no un contador, elija la hoja, eliminando la dependencia del estado. 
Para que funcione hacen falta dos piezas:

- Un _hypertree_ son $d$ capas de árboles XMSS de altura $h' = h \/ d$, donde cada árbol firma la raíz del de abajo. Con $h$ entre 63 y 68 existen $2^64$ hojas, las cuales son 
tantas que la probabilidad de que dos mensajes caigan en la misma es despreciable, y aun así no hace falta generar el árbol completo.

- FORS (_Forest of Random Subsets_), una firma de _pocos_ usos en la base. Si dos mensajes llegan a la misma hoja, 
FORS aguanta que se firme más de una vez sin romperse de golpe.

La firma es la concatenación de un valor aleatorio $R$, la firma FORS y $d$ firmas XMSS. El estándar define doce conjuntos de parámetros: seis tamaños, cada uno con SHA-2 o SHAKE (@parametros).
Además el estándar permite dos variantes:
- Las variantes «s» (_small_) dan firmas más cortas y firmar es más lento 
- Las variantes «f» (_fast_), al revés: firmas mas largas pero firmar es más rápido.

#figure(
  placement: auto, scope: "parent",
  table(
    columns: 7, align: (left, center, center, center, center, center, right),
    table.header([*Conjunto*], [$n$], [$h$], [$d$], [$k$], [Nivel NIST], [*Firma (B)*]),
    ..costos.filter(r => r.esquema == "SLH-DSA").map(r => {
      let p = (
        "SHA2-128s": (16, 63, 7, 14, 1), "SHA2-128f": (16, 66, 22, 33, 1),
        "SHA2-192s": (24, 63, 7, 17, 3), "SHA2-192f": (24, 66, 22, 33, 3),
        "SHA2-256s": (32, 64, 8, 22, 5), "SHA2-256f": (32, 68, 17, 35, 5),
      ).at(r.parametro)
      ([SLH-DSA-#r.parametro], ..p.map(x => str(x)), num(r.firma_B))
    }).flatten(),
  ),
  caption: [Conjuntos de parámetros de SLH-DSA con SHA-2 (FIPS 205, tabla 2). La clave pública mide $2n$ bytes: 32 a 64 B.],
) <parametros>

Además, FIPS 205 añade una _cadena de contexto_ opcional que separa dominios de uso (una firma hecha para un contrato no sirve como firma de un correo), y la opción de firmar de forma determinista o _hedged_ (mezclando aleatoriedad fresca).

El precio de no tener estado es el tamaño, el cual ronda entre 7 856 y 49 856 bytes por firma, frente a unos 2,5 KB de XMSS y 64 B de Ed25519.
