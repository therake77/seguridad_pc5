= Discusión <discusion>

== XMSS se degrada, y lo hace en silencio

La @degradacion resume cómo afecta cada problema medido a los servicios de seguridad de la @servicios-sec.

#figure(
  placement: auto, scope: "parent",
  table(
    columns: (auto, 1fr, 1fr), align: (left, left, left),
    table.header([*Problema*], [*XMSS*], [*SLH-DSA*]),
    [Copia de seguridad o clon], [Repite índices. Con 3 o más repeticiones la falsificación es inmediata; con 2, cuesta horas o días de cómputo. Se pierden autenticación y no repudio.], [Sin efecto: no hay estado.],
    [Varios dispositivos o servidores], [Necesitan coordinación estricta; sin ella, una de cada cuatro firmas repitió índice en nuestra prueba.], [Cada uno firma de forma independiente.],
    [Firmar mucho], [La clave se agota y hay que reemitir certificado. Una clave más alta tarda exponencialmente más en generarse.], [$2^64$ firmas por clave: no se agota en la práctica.],
    [Detectar el problema], [El verificador no puede notarlo; las firmas repetidas son todas válidas.], [No aplica.],
    [Tamaño y velocidad], [Firma de ~2,5 KB y muy rápida.], [Firma de 7,8 a 50 KB; firmar es de 100 a 4 000 veces más lento.],
  ),
  caption: [Cómo se degrada cada esquema ante los problemas medidos.],
) <degradacion>

Lo más preocupante es la forma en que XMSS falla. Una firma ECDSA con un nonce repetido al menos deja una huella que se puede buscar. En XMSS las firmas con índice repetido son todas válidas, y la falsificación también lo es. Para un sistema legal basado en el no repudio esto es especialmente malo: si se sabe que el estado se repitió, cualquier firma con ese índice queda en duda, incluidas las legítimas, y el ciudadano puede repudiarlas con fundamento.

Un ciudadano no es un HSM. Usa su firma desde el DNI, desde el celular, desde la computadora del trabajo; hace copias de seguridad, cambia de teléfono y restaura respaldos sin pensar en ello. La SP 800-208 resuelve el problema prohibiendo exportar la clave y exigiendo hardware dedicado, y el RFC 10033 propone reservar intervalos de índices, sectorizar el árbol o encadenar árboles entre dispositivos. Todo eso funciona para una autoridad de certificación con personal entrenado y procedimientos, pero traslada al ciudadano, o a quien le emite la firma, una carga que no puede asumir de forma confiable para 34 millones de personas.

== Cuándo sí conviene XMSS o LMS

Las firmas con estado no son una mala idea en general. Tienen sentido cuando hay pocos firmantes, pocas firmas y hardware controlado: firmar el firmware de un dispositivo, firmar certificados desde una autoridad raíz que vive fuera de línea, o firmar actualizaciones de software. En esos casos sus firmas pequeñas y rápidas son una ventaja real, y por eso se recomiendan justamente para firmar firmware (la NSA, por ejemplo, las exige para ese uso en su guía CNSA 2.0).

== Limitaciones del experimento

- Nuestra implementación de XMSS es didáctica. Una implementación optimizada (con BDS, vectorización y varios núcleos) generaría claves más rápido, pero el crecimiento seguiría siendo $2^h$. XMSS#super[MT] (varias capas) reduce el costo de generar claves, pero no elimina el estado.
- Los costos de la prueba 2 son exactos para nuestra implementación; el atacante real podría usar GPU o hardware dedicado, lo que solo hace más fácil la falsificación.
- En la prueba 3 el `fsync` se midió en una máquina virtual; en un disco o en una tarjeta inteligente real puede costar bastante más.
- Los perfiles de uso de la prueba 4 son supuestos. Cambiar los números cambia los días exactos, pero no la conclusión: cualquier perfil de alto volumen agota claves pequeñas en días, y las claves grandes son caras de generar.
