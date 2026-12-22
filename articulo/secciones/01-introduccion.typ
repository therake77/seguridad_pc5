= Introducción

Las firmas digitales son uno de los mecanismos criptográficos más presentes en las comunicaciones por red, permitiendo validar la identidad de quien lo firma y garantizando también la integridad del mensaje. 
En muchos lugares, éstas firmas alcanzan un valor hasta legal, como por ejemplo, los certificados emitidos en el Perú con DNI digital.

Casi todas las firmas en uso dependen de primitivas como la factorización de enteros (RSA) y el logaritmo discreto (DSA, ECDSA, EdDSA). 
Sin embargo, el algoritmo de Shor @shor1994 resuelve ambos problemas en tiempo polinomial en un computador cuántico suficientemente grande. 
Por este motivo, el NIST publicó en 2024 tres estándares poscuánticos, entre ellos SLH-DSA (FIPS 205) @fips205, fijando en 2026 el calendario para retirar RSA y las curvas elípticas, que dejarán de estar permitidas al terminar 2035 @ir8547.

SLH-DSA no fue la primera firma basada en hash que se estandarizó. Antes estaban XMSS @rfc8391 y LMS @rfc8554, que el NIST aprobó en 2020 en la SP 800-208 @sp800-208.
Sus firmas son más pequeñas y más rápidas, pero imponen una condición: el firmante debe llevar la cuenta de qué claves de un solo uso ya gastó. 
Ese contador dota de un _estado_, a la firma que, si alguna vez se repite, el esquema se rompe. SLH-DSA se diseñó para eliminarlo.

Este artículo revisa el estándar SLH-DSA con dos objetivos. El primero es explicar de dónde viene y cómo funciona. El segundo es comprobar en la práctica el problema que motivó su diseño. Para eso comparamos XMSS con SLH-DSA en un escenario donde el manejo del estado es especialmente difícil, la firma digital de todos los ciudadanos de un país, 
y medimos cuánto cuesta generar claves, qué ocurre cuando un índice se repite, cuánto cuesta mantener el estado y cuándo se agotan las claves.

