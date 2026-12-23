= Conclusiones <conclusiones>

SLH-DSA es la última etapa de una línea de trabajo que empezó con las firmas de un solo uso de Lamport. Toma los árboles de Merkle de XMSS, los organiza en un _hypertree_ y usa el hash del mensaje, en vez de un contador, para elegir la hoja. FORS cubre el caso poco probable de que dos mensajes caigan en la misma hoja. Con eso se obtiene una firma cuya seguridad depende solo de la función hash y que no obliga al firmante a guardar nada entre una firma y la siguiente. El costo son firmas de 7,8 a 50 KB y un tiempo de firma mayor.

El experimento muestra la importancia de la decisión de diseño. XMSS firma entre 50 y 2 700 veces más rápido que SLH-DSA (aunque la ventaja baja a menos del doble cuando el estado se guarda de forma segura en disco) y su firma es tres veces más pequeña que la menor de SLH-DSA. Sin embargo, cuando se firman grandes volúmenes presenta tres problemas. 
- Generar claves que admitan muchas firmas cuesta exponencialmente más. 
- El estado se repite en situaciones cotidianas, como restaurar una copia de seguridad. 
- Cuando se repiten varios índices, un atacante puede fabricar firmas falsas que el verificador acepta

El tamaño y la lentitud de SLH-DSA son un costo conocido que se puede planificar. Exigir que un servicio replicado mantenga un contador sin equivocarse nunca, a lo largo de millones de firmas, de copias de seguridad y de fallos de hardware, es un riesgo mucho más difícil de controlar. Por eso, entre las firmas basadas en hash, SLH-DSA es la opción adecuada para firmar grandes volúmenes de documentos, mientras que XMSS y LMS siguen teniendo sentido cuando hay pocas firmas, un solo firmante y hardware dedicado.
