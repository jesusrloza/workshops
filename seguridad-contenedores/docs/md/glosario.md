# Glosario

> Los términos del taller en una o dos frases. En la guía HTML, la **primera vez** que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima o tócalo para ver la definición.

## Vulnerabilidades

### CVE

*También:* `CVEs`

Identificador único de una vulnerabilidad publicada (`CVE-2024-1135`). Solo le pone nombre; la gravedad la dan CVSS, EPSS y KEV. Ver [00 · Conceptos](00-conceptos.md).

### CVSS

Puntuación de 0 a 10 de qué tan grave sería una vulnerabilidad si se explota. De ella salen las severidades `LOW`, `MEDIUM`, `HIGH` y `CRITICAL`. Ver [00 · Conceptos](00-conceptos.md#cvss-epss-y-kev-tres-preguntas-distintas).

### EPSS

Probabilidad (0 a 100 %) de que una vulnerabilidad se explote en los próximos 30 días, calculada a diario por FIRST. Grype la muestra en su tabla. Ver [01 · Escanear](../../exercises/01-escanear/README.md).

### KEV

*Known Exploited Vulnerabilities*: catálogo de CISA con las vulnerabilidades que **ya se explotan**. Lo que está en KEV se arregla primero. Ver [00 · Conceptos](00-conceptos.md#cvss-epss-y-kev-tres-preguntas-distintas).

### Versión arreglada

*También:* `fixed version`, `con arreglo`

La primera versión de un paquete que corrige la vulnerabilidad. Si existe, el hallazgo es accionable: basta con actualizar. Ver [01 · Escanear](../../exercises/01-escanear/README.md).

### Triage

*También:* `triar`

Decidir qué hacer con cada hallazgo: arreglar, declarar que no aplica, aceptar el riesgo por un tiempo o marcarlo como falso positivo. Ver [02 · Triar](../../exercises/02-triar/README.md).

### Falso positivo

Un hallazgo que el escáner reporta pero no existe: versión mal detectada o paquete confundido con otro. Distinto de «no aplica», donde el CVE sí existe pero no se puede explotar en esta imagen. Ver [02 · Triar](../../exercises/02-triar/README.md).

## Herramientas y formatos

### Trivy

Escáner de vulnerabilidades, secretos y configuraciones de Aqua Security (Apache 2.0). Es el escáner de referencia de la puerta del taller. Ver [01 · Escanear](../../exercises/01-escanear/README.md).

### Grype

Escáner de vulnerabilidades de Anchore (Apache 2.0). En el taller sirve de segunda opinión. Ver [01 · Escanear](../../exercises/01-escanear/README.md).

### SARIF

*Static Analysis Results Interchange Format*: formato JSON estándar para resultados de herramientas de análisis. Lo leen GitHub, GitLab y muchos editores. Ver [01 · Escanear](../../exercises/01-escanear/README.md).

### SBOM

*Software Bill of Materials*: el inventario de paquetes y versiones de una imagen, en un formato estándar (CycloneDX o SPDX). Ver [00 · Conceptos](00-conceptos.md).

### VEX

*También:* `OpenVEX`

Documento estándar que afirma si un producto está afectado por un CVE y por qué. OpenVEX es una de sus formas, en JSON; la leen Trivy y Grype. Ver [02 · Triar](../../exercises/02-triar/README.md).

### purl

*Package URL*: identificador de un paquete con su ecosistema y versión, como `pkg:pypi/wheel@0.41.1`. Las excepciones lo usan para no aplicar a otros paquetes. Ver [02 · Triar](../../exercises/02-triar/README.md).

### Cadena de suministro

*También:* `supply chain`

Todo lo que interviene en tu imagen antes de que llegue a producción: imagen base, dependencias, build y registry. Ver [00 · Conceptos](00-conceptos.md).
