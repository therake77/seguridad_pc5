= Discusión <discusion>

== Degradación de XMSS

La @degradacion resume cómo afecta cada problema medido a los servicios de seguridad de la @servicios-sec.

#figure(
  placement: auto, scope: "parent",
  table(
    columns: (auto, 1fr, 1fr), align: (left, left, left),
    table.header([*Problema*], [*XMSS*], [*SLH-DSA*]),
    [Copia de seguridad o clon], [Repite índices. Con 3 o más repeticiones la falsificación es inmediata; con 2, cuesta desde minutos de cómputo hasta ser inalcanzable, según el índice. Se pierden autenticación y no repudio.], [Sin efecto: no hay estado.],
    [Varios dispositivos o servidores], [Necesitan coordinación estricta; sin ella, una de cada cuatro firmas repitió índice en nuestra prueba.], [Cada uno firma de forma independiente.],
    [Firmar mucho], [La clave se agota y hay que reemitir certificado. Una clave más alta tarda exponencialmente más en generarse.], [$2^64$ firmas por clave: no se agota en la práctica.],
    [Detectar el problema], [El verificador no puede notarlo; las firmas repetidas son todas válidas.], [No aplica.],
    [Tamaño y velocidad], [Firma de ~2,5 KB y muy rápida.], [Firma de 7,8 a 50 KB; firmar es de 50 a 2 700 veces más lento.],
  ),
  caption: [Cómo se degrada cada esquema ante los problemas medidos.],
) <degradacion>

La forma en la que XMSS falla es fatal, debido a que en XMSS las firmas con índice repetido son todas válidas, y la falsificación también lo es. Para un sistema legal basado en el no repudio esto es especialmente malo, pues si se sabe que el estado se repitió, cualquier firma con ese índice queda en duda, incluidas las legítimas, y su titular puede repudiarlas con fundamento.

Un servicio que firma millones de documentos, para atender la carga, reparte la firma entre varios servidores, se replica para tolerar fallos, hace copias de seguridad y restaura máquinas virtuales cuando algo falla. Cada una de esas operaciones rutinarias puede duplicar el estado. La SP 800-208 resuelve el problema prohibiendo exportar la clave y exigiendo hardware dedicado, y el RFC 10033 propone reservar intervalos de índices, sectorizar el árbol o encadenar árboles entre dispositivos. Todo eso funciona para una autoridad raíz que firma pocas veces al año y vive fuera de línea. En un servicio de alto volumen, en cambio, obliga a coordinar el estado entre todas las réplicas y convierte cada error en una posible falsificación.

== Cuándo sí conviene XMSS o LMS

Las firmas con estado no son una mala idea en general. Tienen sentido cuando hay pocos firmantes, pocas firmas y hardware controlado: firmar el firmware de un dispositivo, firmar certificados desde una autoridad raíz que vive fuera de línea, o firmar actualizaciones de software. En esos casos sus firmas pequeñas y rápidas son una ventaja real, y por eso se recomiendan justamente para firmar firmware (la NSA, por ejemplo, las exige para ese uso en su guía CNSA 2.0).

== Limitaciones del experimento

- Nuestra implementación de XMSS es didáctica. Una implementación optimizada (con BDS, vectorización y varios núcleos) generaría claves más rápido, pero el crecimiento seguiría siendo $2^h$. XMSS#super[MT] (varias capas) reduce el costo de generar claves, pero no elimina el estado.
- Los costos de la prueba 2 son exactos para nuestra implementación; el atacante real podría usar GPU o hardware dedicado, lo que solo hace más fácil la falsificación.
- El costo de forzar la escritura en disco de la prueba 3 depende mucho del hardware y del sistema operativo. En nuestra unidad NVMe fue de unos 3 ms por firma; en un módulo especializado de hardware o una tarjeta inteligente puede ser muy distinto.
