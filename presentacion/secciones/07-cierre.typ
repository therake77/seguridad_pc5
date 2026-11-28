#import "../comun.typ": *

#focus-slide[
  ML-DSA para el día a día.

  SLH-DSA para las firmas que tienen que seguir valiendo *aunque algún día caigan los retículos*.
]

// Respaldo

#slide(title: [Fuentes], config: config-common(freeze-slide-counter: true))[
  #set text(size: 0.62em)
  - J. Buchmann, E. Dahmen, M. Szydlo, «Hash-based Digital Signature Schemes», en D. J. Bernstein, J. Buchmann, E. Dahmen (eds.), _Post-Quantum Cryptography_, Springer, 2009, pp. 35–93.
  - A. Hülsing, «W-OTS+ – Shorter Signatures for Hash-Based Signature Schemes», AFRICACRYPT 2013, LNCS 7918, pp. 173–188.
  - J. Buchmann, E. Dahmen, A. Hülsing, «XMSS – A Practical Forward Secure Signature Scheme Based on Minimal Security Assumptions», PQCrypto 2011, LNCS 7071.
  - L. Reyzin, N. Reyzin, «Better than BiBa: Short One-Time Signatures with Fast Signing and Verifying», ACISP 2002.
  - D. J. Bernstein, A. Hülsing, S. Kölbl, R. Niederhagen, J. Rijneveld, P. Schwabe, «The SPHINCS+ Signature Framework», ACM CCS 2019.
  - FIPS 205, _Stateless Hash-Based Digital Signature Standard_, NIST, 2024-08-13. \ #link("https://nvlpubs.nist.gov/nistpubs/FIPS/NIST.FIPS.205.pdf")
  - Open Quantum Safe, parámetros de SLH-DSA. #link("https://openquantumsafe.org/liboqs/algorithms/sig/slh-dsa")
  - OpenSSL, `EVP_PKEY-SLH-DSA(7)`. #link("https://docs.openssl.org/3.5/man7/EVP_PKEY-SLH-DSA")
  - OpenSSL, `EVP_SIGNATURE-SLH-DSA(7)`. #link("https://docs.openssl.org/3.5/man7/EVP_SIGNATURE-SLH-DSA/")
  - Paquete `slh-dsa` en PyPI. #link("https://pypi.org/project/slh-dsa")
  - Análisis paso a paso de una firma SLH-DSA real. #link("https://di-mgt.com.au/pqc-00-slhdsa.html")
]
