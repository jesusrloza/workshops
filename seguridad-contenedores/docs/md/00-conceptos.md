# 00 · Conceptos: el vocabulario de una auditoría de imágenes

> **Objetivo:** entender qué mide un escáner, qué significan los números de un reporte y qué evidencias te va a pedir un área de ciberseguridad antes de dejar pasar una imagen.

**Tiempo:** 15 min de lectura · Sin comandos

## El hilo del taller

Partes de una imagen de `lab-app` hecha **mal a propósito**: base vieja, dependencias de 2022, corre como root, un secreto dentro de una capa y herramientas de build que no hacen falta en ejecución. Módulo a módulo la endureces hasta que pasa una **puerta de auditoría** (módulo 09) y entregas un **paquete de evidencias** (módulo 10).

## Qué es una vulnerabilidad conocida

### CVE

*Common Vulnerabilities and Exposures*: un identificador único para una vulnerabilidad publicada, como `CVE-2024-1135`. No dice qué tan grave es: solo le pone nombre, para que todos (escáneres, proveedores, auditores) hablen de lo mismo. Hay otros catálogos con sus propios ids, como los avisos de GitHub (`GHSA-…`); un mismo problema puede tener los dos.

### Paquete afectado y versión arreglada

Una vulnerabilidad afecta a **un paquete en ciertas versiones**. Cuando el proyecto (o la distribución, como Debian) publica una versión que la corrige, esa es la **versión arreglada** (*fixed version*). Si no la hay todavía, no puedes actualizar: solo mitigar o aceptar el riesgo.

> 💡 Las distribuciones **parchan** sin cambiar la versión principal: `libc6 2.36-9+deb12u3` es la `glibc` 2.36 con los arreglos de seguridad de Debian. Por eso un escáner necesita la base de datos **de cada distribución**, no solo la lista general de CVE.

## CVSS, EPSS y KEV: tres preguntas distintas

| Medida | Pregunta que contesta | Escala | Quién la publica |
|---|---|---|---|
| **CVSS** | ¿Qué tan grave es **si** se explota? | 0 a 10 → `LOW`, `MEDIUM`, `HIGH`, `CRITICAL` | NVD, la distribución o el proyecto (pueden no coincidir) |
| **EPSS** | ¿Qué tan **probable** es que se explote en los próximos 30 días? | 0 a 100 % (y el percentil) | FIRST, con un modelo estadístico que se actualiza a diario |
| **KEV** | ¿Ya **se está explotando** de verdad? | Sí o no | CISA (agencia de ciberseguridad de EE. UU.), con un catálogo público |

Un CVE `CRITICAL` con EPSS de 0.1 % puede esperar a la siguiente actualización. Un `HIGH` que está en KEV, no: en el ejercicio 01 verás que el hallazgo más urgente de la imagen mala es un `HIGH` (CVE-2023-4911, en la `glibc`) que está en KEV con EPSS en el percentil 99.

> ⚠️ **La severidad depende de quién la mida.** Debian puede calificar como `LOW` un CVE que NVD califica como `HIGH`, porque en su paquete la función vulnerable no se compila. Trivy usa la severidad de la distribución cuando existe y te avisa cuando toma la de otro proveedor (`Using severities from other vendors`).

## Escáner y base de datos

Un escáner de imágenes (Trivy, Grype) **no ejecuta** la imagen ni busca fallas en el código. Hace dos cosas:

1. **Inventario:** lee las capas y lista qué paquetes hay y en qué versión (la base de `dpkg` o `apk`, los `METADATA` de Python, los `package.json`, los binarios de Go…).
2. **Cruce:** compara ese inventario con una **base de datos** de vulnerabilidades conocidas.

De ahí salen sus límites:

- Solo encuentra lo **conocido y publicado**. Un error en tu propio código no sale.
- Lo que no reconoce, no lo cruza: un binario copiado a mano o un programa compilado sin metadatos pasan sin hallazgos.
- Dos escáneres con bases distintas dan **números distintos** (en el 01: 12 221 frente a 921). Se fija uno como referencia.
- El resultado **caduca**: la misma imagen, escaneada un mes después, tiene CVE nuevos.

## SBOM

*Software Bill of Materials*: el **inventario** de la imagen (paso 1 de arriba), guardado como documento. Si mañana se publica un CVE grave en una librería, con los SBOM de tus imágenes sabes en minutos cuáles la llevan, sin volver a escanearlas. Los formatos estándar son **CycloneDX** (el que usa este taller) y **SPDX**. Módulo 05.

## VEX

*Vulnerability Exploitability eXchange*: un documento en el que alguien afirma si un producto **está afectado** o no por un CVE, y por qué (`not_affected` + una justificación, como «el código vulnerable no se ejecuta»). Es la forma estándar de documentar una excepción, y la leen varios escáneres. Este taller usa **OpenVEX**. Módulo 02.

## Cadena de suministro

Tu imagen es la última pieza de una cadena: la imagen base (que hizo otro), los paquetes del sistema, las dependencias de PyPI, el `Containerfile`, la máquina donde se construye y el registry donde se publica. Un ataque a la cadena de suministro mete código malicioso en **cualquiera** de esos eslabones, no en tu app. Las defensas que verás:

| Eslabón | Riesgo | Defensa (módulo) |
|---|---|---|
| Imagen base | Vieja, con CVE; o cambiada en el registry sin que te enteres | Base mínima y fijada por *digest* (03) |
| Build | `curl \| sh`, secretos en capas, root | Containerfile revisado con linter (04) |
| Lo que hay dentro | No saber qué llevas | SBOM (05) |
| Registry | Alguien sube otra imagen con el mismo nombre | Firma y verificación con cosign (06) |

## Qué pide un auditor

Un área de ciberseguridad no te pide «que sea segura»: te pide **evidencias** que pueda revisar. En este taller, las acordadas son:

| Evidencia | Formato | Criterio |
|---|---|---|
| Reporte de vulnerabilidades | Trivy, en JSON | **Ninguna CRITICAL o HIGH con arreglo disponible** |
| Excepciones | OpenVEX, o `.trivyignore.yaml` con motivo | Cada una justificada, acotada al paquete y con caducidad |
| SBOM | CycloneDX | Generado de la imagen final y adjunto a ella |
| Firma | cosign | Se verifica con la llave pública; una imagen sin firma se rechaza |
| Configuración de ejecución | Quadlet / `podman inspect` | Sin root, sin capacidades extra, sistema de archivos de solo lectura, secretos fuera de la imagen |

## La ruta

| # | Módulo | Qué se lleva la imagen |
|---|---|---|
| 01 | [Escanear una imagen](../../exercises/01-escanear/README.md) | El primer reporte (y las bases de datos para trabajar sin red) |
| 02 | [Leer y triar un reporte](../../exercises/02-triar/README.md) | La lista de qué arreglar y las primeras excepciones justificadas |
| 03 | Elegir la imagen base | Menos CVE; `FROM` fijado por *digest* |
| 04 | Containerfile seguro | Sin root, sin secretos en capas, multi-stage |
| 05 | SBOM | Su inventario en CycloneDX |
| 06 | Firmar y verificar | Su firma |
| 07 | Mínimo privilegio al correr | Las medidas de ejecución |
| 08 | Secretos en tiempo de ejecución | El secreto, fuera de la imagen |
| 09 | La puerta de auditoría | Pasa |
| 10 | Reto final | El paquete de evidencias de una imagen nueva |

## Glosario

Los términos del taller están en el [glosario](glosario.md).
