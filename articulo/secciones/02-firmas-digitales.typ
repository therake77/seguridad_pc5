= Firmas digitales y servicios de seguridad <servicios-sec>

== Esquema de una firma digital

Un esquema de firma consta de tres algoritmos: 
- `KeyGen` produce un par de claves. 
- `Sign` usa la clave privada para firmar un mensaje. 
- `Verify` usa la clave pública para aceptar o rechazar. 

Si el esquema es seguro, nadie sin la clave privada puede producir una firma válida para un mensaje nuevo.

De esa propiedad salen los servicios de seguridad que entrega la firma (@servicios). La firma no da confidencialidad: el documento firmado sigue siendo legible por cualquiera.

#figure(
  placement: auto, scope: "parent",
  table(
    columns: (auto, 1fr, 1fr), align: (left, left, left),
    table.header([*Servicio*], [*Qué significa*], [*Por qué lo da la firma*]),
    [Autenticación de origen], [El documento viene de quien dice venir.], [Solo el dueño de la clave privada puede producir la firma.],
    [Integridad], [El documento no cambió desde que se firmó.], [Cambiar un bit cambia el hash y la firma deja de verificar.],
    [No repudio], [El firmante no puede negar después que firmó.], [Si nadie más pudo firmar, la firma es prueba ante terceros.],
    [Confidencialidad], [Solo el destinatario puede leerlo.], [*No la da*: hace falta cifrado aparte.],
  ),
  caption: [Servicios de seguridad de una firma digital.],
) <servicios>

El no repudio es el servicio más exigente, porque depende de que _nadie más_ haya podido firmar nunca. 
Si existe cualquier forma de falsificar, por pequeña que sea, el firmante puede decir con razón «esa firma no es mía» y nadie puede demostrar lo contrario. 

== DSA y la familia DSS

_Digital Signature Algorithm_ (DSA) fue propuesto por el NIST en 1991 y publicado en 1994 como FIPS 186, el _Digital Signature Standard_ @fips186-5. 
Es una variante de las firmas de ElGamal y Schnorr sobre el grupo multiplicativo de un primo grande, y su seguridad depende de que el logaritmo discreto sea difícil. 
Las revisiones posteriores del estándar añadieron RSA, ECDSA (DSA sobre curvas elípticas, con claves mucho más cortas) y, en FIPS 186-5 de 2023, EdDSA. 
Esa misma revisión retiró DSA para generar firmas nuevas: ya solo se acepta para verificar firmas antiguas.

DSA tiene la debilidad que para cada firma se elige un número aleatorio $k$ que nunca debe repetirse: con dos firmas que usen el mismo $k$ se despeja la clave privada con álgebra elemental. 
En 2010 así se extrajo la clave con la que Sony firmaba el software de la PlayStation 3, porque su implementación de ECDSA usaba siempre el mismo $k$ @fail0verflow. 
Las firmas basadas en hash con estado tienen un problema muy parecido: el índice cumple el papel de $k$, y repetirlo también es catastrófico.

== Limitaciones de las firmas clásicas

- *Dependen de un problema matemático concreto.* Si alguien resuelve el logaritmo discreto o la factorización, todas caen a la vez. Shor hace exactamente eso.
- *Dependen de la aleatoriedad.* Un $k$ repetido o sesgado filtra la clave privada.
- *Dependen de una función hash.* Todas firman el hash del mensaje, no el mensaje. Si la función hash permite colisiones, la firma de un documento vale también para otro.
