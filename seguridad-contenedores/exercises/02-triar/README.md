# 02 · Leer y triar un reporte

> **Objetivo:** pasar de «12 000 vulnerabilidades» a una lista corta de decisiones: qué se arregla, qué no aplica y qué se acepta por un tiempo, con cada excepción **justificada** en un formato que un auditor pueda revisar (`.trivyignore.yaml` y OpenVEX).

**Tiempo:** 40 min · **Conceptos:** triage, falso positivo, *not affected*, excepción con caducidad, `.trivyignore.yaml`, OpenVEX, justificaciones de VEX, plantillas de Trivy

Triar es decidir, hallazgo por hallazgo (o grupo por grupo), una de estas cosas:

| Decisión | Cuándo | Cómo queda registrada |
|---|---|---|
| **Arreglar** | Hay versión arreglada y el paquete se usa | Cambio en el Containerfile o en las dependencias |
| **No aplica** (*not affected*) | El código vulnerable no está o no se ejecuta en esta imagen | Declaración VEX con su justificación |
| **Aceptar el riesgo por un tiempo** | Aplica, pero arreglarlo hoy no es posible o no compensa | Excepción con motivo, responsable y **fecha de caducidad** |
| **Falso positivo** | El escáner se equivoca (versión mal detectada, paquete mal identificado) | Excepción con la prueba; y, si se puede, avisar al proyecto del escáner |

> ⚠️ Una excepción **no arregla nada**: solo deja por escrito por qué un hallazgo no bloquea. Si arreglar cuesta lo mismo que justificar (actualizar una dependencia), se arregla.

## Antes de empezar

```console
$ bash exercises/02-triar/check.sh --pre
```

Necesitas lo del ejercicio 01: `trabajo/sc-app-mala.tar`, `evidencias/trivy-mala.json` y el volumen `sc-cache`.

## Pasos

### Paso 1 — Carga los atajos

Como en el 01, todo desde la carpeta del taller:

```console
$ source scripts/herramientas.sh
```

### Paso 2 — ¿De dónde salen 12 000?

No hace falta volver a escanear: `trivy convert` lee el JSON guardado y lo escribe en otro formato. Con una **plantilla** (`--format template`) sacas solo el nombre del paquete de cada hallazgo y los cuentas:

```console
$ trivy convert --format template --template '{{range .}}{{range .Vulnerabilities}}{{.PkgName}}{{"\n"}}{{end}}{{end}}' evidencias/trivy-mala.json | sort | uniq -c | sort -rn | head -n 5
  11322 linux-libc-dev
     59 openssl
     59 libssl3
     55 libc6-dev
     55 libc6
```

```anatomia
trivy convert --format template --template '{{range .}}{{range .Vulnerabilities}}{{.PkgName}}{{"\n"}}{{end}}{{end}}' evidencias/trivy-mala.json
convert → convierte un reporte JSON ya guardado a otro formato, sin escanear (y sin base de datos)
--format template → la salida la decide una plantilla de Go
{{range .}} → recorre cada objetivo del reporte (el sistema operativo, cada paquete de Python…); cada `range` se cierra con su `{{end}}`
{{range .Vulnerabilities}} → dentro de cada objetivo, recorre sus hallazgos
{{.PkgName}}{{"\n"}} → de cada hallazgo, escribe el nombre del paquete y un salto de línea
evidencias/trivy-mala.json → el reporte del ejercicio 01
```

> 🐚 **Shell · contar repetidos:** `sort | uniq -c | sort -rn` es el contador clásico: ordena, cuenta las líneas iguales y ordena de más a menos. Funciona con cualquier lista.

**11 322 de 12 193** son de un solo paquete. ¿Qué es?

```console
$ trivy convert --format template --template '{{range .}}{{range .Vulnerabilities}}{{if eq .PkgName "linux-libc-dev"}}{{.VulnerabilityID}} {{.Severity}} {{.Title}}{{"\n"}}{{end}}{{end}}{{end}}' evidencias/trivy-mala.json | head -n 3
CVE-2023-25775 CRITICAL kernel: irdma: Improper access control
CVE-2024-47685 CRITICAL kernel: netfilter: nf_reject_ipv6: fix nf_reject_ip6_tcphdr_put()
CVE-2025-39682 CRITICAL kernel: tls: fix handling of zero-length records on the rx_list
```

Todos dicen `kernel:`. `linux-libc-dev` son las **cabeceras** del kernel (archivos `.h` para compilar programas en C), no el kernel. Y un contenedor **no tiene kernel propio**: usa el del host. Esos CVE se arreglan actualizando el kernel de la máquina que corre los contenedores, no la imagen. Por eso Grype ni los cuenta (en el 01 viste `0`).

**Decisión:** no aplica. Pero **no** se escriben 11 322 excepciones: la imagen ni siquiera necesita ese paquete en ejecución (lo trae la imagen base de Python para compilar extensiones). Se quita al cambiar de imagen base, en el módulo 03.

### Paso 3 — Solo lo que bloquea la puerta

La puerta del taller mira CRITICAL y HIGH **con arreglo**. Con la misma plantilla y un `if .FixedVersion` (solo lo que tiene versión arreglada):

```console
$ trivy convert --severity CRITICAL,HIGH --format template --template '{{range .}}{{range .Vulnerabilities}}{{if .FixedVersion}}{{.PkgName}}{{"\n"}}{{end}}{{end}}{{end}}' evidencias/trivy-mala.json | sort | uniq -c | sort -rn | head -n 4
   1819 linux-libc-dev
     12 libexpat1
     11 openssl
     11 libssl3
```

De los 1 941 del sistema operativo, 1 819 son otra vez `linux-libc-dev`. El resto (`libexpat1`, `openssl`, la `glibc`…) son paquetes de Debian con arreglo publicado: la imagen base es de julio de 2023 y nunca se actualizó. **Decisión:** arreglar, con una base nueva (módulo 03).

Ahora los paquetes de Python, que son **tuyos** (los eligió `requirements.txt`). `--pkg-types library` deja solo los del lenguaje y `--table-mode detailed` quita el resumen:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --pkg-types library --severity CRITICAL,HIGH --ignore-unfixed --table-mode detailed

Python (python-pkg)
===================
Total: 9 (HIGH: 9, CRITICAL: 0)

┌───────────────────────┬────────────────┬──────────┬────────┬───────────────────┬───────────────┬─────────────────────────────────────────────────────────────┐
│        Library        │ Vulnerability  │ Severity │ Status │ Installed Version │ Fixed Version │                            Title                            │
├───────────────────────┼────────────────┼──────────┼────────┼───────────────────┼───────────────┼─────────────────────────────────────────────────────────────┤
│ Flask (METADATA)      │ CVE-2023-30861 │ HIGH     │ fixed  │ 2.2.2             │ 2.3.2, 2.2.5  │ flask: Possible disclosure of permanent session cookie due  │
│                       │                │          │        │                   │               │ to missing Vary: Cookie...                                  │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2023-30861                  │
├───────────────────────┼────────────────┤          │        │                   ├───────────────┼─────────────────────────────────────────────────────────────┤
│ Werkzeug (METADATA)   │ CVE-2023-25577 │          │        │                   │ 2.2.3         │ python-werkzeug: high resource usage when parsing multipart │
│                       │                │          │        │                   │               │ form data with many fields...                               │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2023-25577                  │
│                       ├────────────────┤          │        │                   ├───────────────┼─────────────────────────────────────────────────────────────┤
│                       │ CVE-2024-34069 │          │        │                   │ 3.0.3         │ python-werkzeug: user may execute code on a developer's     │
│                       │                │          │        │                   │               │ machine                                                     │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2024-34069                  │
├───────────────────────┼────────────────┤          │        ├───────────────────┼───────────────┼─────────────────────────────────────────────────────────────┤
│ gunicorn (METADATA)   │ CVE-2024-1135  │          │        │ 20.1.0            │ 22.0.0        │ python-gunicorn: HTTP Request Smuggling due to improper     │
│                       │                │          │        │                   │               │ validation of Transfer-Encoding headers                     │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2024-1135                   │
│                       ├────────────────┤          │        │                   │               ├─────────────────────────────────────────────────────────────┤
│                       │ CVE-2024-6827  │          │        │                   │               │ gunicorn: HTTP Request Smuggling in benoitc/gunicorn        │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2024-6827                   │
├───────────────────────┼────────────────┤          │        ├───────────────────┼───────────────┼─────────────────────────────────────────────────────────────┤
│ redis (METADATA)      │ CVE-2023-28859 │          │        │ 4.3.4             │ 4.5.4, 4.4.4  │ redis: Async command information disclosure                 │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2023-28859                  │
├───────────────────────┼────────────────┤          │        ├───────────────────┼───────────────┼─────────────────────────────────────────────────────────────┤
│ setuptools (METADATA) │ CVE-2024-6345  │          │        │ 65.5.1            │ 70.0.0        │ pypa/setuptools: Remote code execution via download         │
│                       │                │          │        │                   │               │ functions in the package_index module in...                 │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2024-6345                   │
│                       ├────────────────┤          │        │                   ├───────────────┼─────────────────────────────────────────────────────────────┤
│                       │ CVE-2025-47273 │          │        │                   │ 78.1.1        │ setuptools: Path Traversal Vulnerability in setuptools      │
│                       │                │          │        │                   │               │ PackageIndex                                                │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2025-47273                  │
├───────────────────────┼────────────────┤          │        ├───────────────────┼───────────────┼─────────────────────────────────────────────────────────────┤
│ wheel (METADATA)      │ CVE-2026-24049 │          │        │ 0.41.1            │ 0.46.2        │ wheel: wheel: Privilege Escalation or Arbitrary Code        │
│                       │                │          │        │                   │               │ Execution via malicious wheel file...                       │
│                       │                │          │        │                   │               │ https://avd.aquasec.com/nvd/cve-2026-24049                  │
└───────────────────────┴────────────────┴──────────┴────────┴───────────────────┴───────────────┴─────────────────────────────────────────────────────────────┘
```

### Paso 4 — Decide, una por una

Para cada fila, dos preguntas: **¿el código vulnerable corre en esta imagen?** y **¿cuánto cuesta arreglarlo?**

| Paquete | CVE | ¿Corre en ejecución? | Decisión |
|---|---|---|---|
| Flask, Werkzeug, redis | 4 CVE | Sí: es la app | **Arreglar**: subir versiones en `requirements.txt` (03) |
| gunicorn | CVE-2024-1135, CVE-2024-6827 | Sí: es el servidor web; *request smuggling* es grave detrás de un proxy | **Arreglar** ya (03) |
| setuptools | CVE-2024-6345, CVE-2025-47273 | No: solo lo usa `pip` al **instalar** durante el build | **Excepción temporal**, hasta quitarlo con multi-stage (04) |
| wheel | CVE-2026-24049 | No: solo se usa al instalar paquetes `.whl` en el build | **No aplica** (VEX), hasta quitarlo (04) |

> 💡 CVE-2024-34069 de Werkzeug («ejecutar código en la máquina del desarrollador») solo aplica con el depurador de Werkzeug activo, y gunicorn no lo usa. Podrías justificar que no aplica… pero actualizar Werkzeug cuesta una línea. Se arregla.

### Paso 5 — Excepciones con motivo: `.trivyignore.yaml`

Trivy lee excepciones de un archivo. El formato clásico (`.trivyignore`) es una lista de CVE, con el motivo como comentario opcional. El formato **YAML** obliga a escribirlo en campos que Trivy entiende y muestra en el reporte. Crea `evidencias/trivyignore.yaml` con tu editor:

```yaml
# Excepciones justificadas para localhost/sc-app:mala (formato YAML de Trivy).
# Cada una dice QUÉ se ignora (id + purls), POR QUÉ (statement) y HASTA CUÁNDO (expired_at).
vulnerabilities:
  - id: CVE-2024-6345
    purls:
      - pkg:pypi/setuptools@65.5.1
    statement: "setuptools solo se usa en el build para instalar dependencias; la app no lo importa. Se quita de la imagen final con multi-stage (módulo 04)."
    expired_at: 2027-03-31
  - id: CVE-2025-47273
    purls:
      - pkg:pypi/setuptools@65.5.1
    statement: "Mismo caso: PackageIndex solo se usa al instalar paquetes en el build, nunca en ejecución. Se quita en el módulo 04."
    expired_at: 2027-03-31
```

| Campo | Para qué |
|---|---|
| `id` | El CVE |
| `purls` | **Solo** en este paquete y versión. Sin esto, la excepción valdría para cualquier paquete con ese CVE, también uno que sí corre |
| `statement` | El motivo. Trivy lo muestra junto al hallazgo suprimido |
| `expired_at` | La caducidad. Pasada esa fecha, Trivy **deja de aplicarla** y el hallazgo vuelve a bloquear. Pon una fecha unos 3 meses adelante |

Escanea con las excepciones:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --pkg-types library --severity CRITICAL,HIGH --ignore-unfixed --table-mode detailed --ignorefile evidencias/trivyignore.yaml --show-suppressed | grep -E '^Total|^Suppressed'
Total: 7 (HIGH: 7, CRITICAL: 0)
Suppressed Vulnerabilities (Total: 2)
```

```anatomia
trivy image … --ignorefile evidencias/trivyignore.yaml --show-suppressed
--ignorefile evidencias/trivyignore.yaml → de dónde leer las excepciones (por defecto busca `.trivyignore` y `.trivyignore.yaml` en la carpeta actual)
--show-suppressed → además de lo que queda, lista lo que se suprimió **y por qué**: lo que necesita ver un auditor
```

### Paso 6 — La versión estándar: OpenVEX

`.trivyignore.yaml` solo lo entiende Trivy. **VEX** (*Vulnerability Exploitability eXchange*) es un formato estándar para decir «este producto no está afectado por este CVE, por esta razón». Lo leen Trivy, Grype y otras herramientas, y lo puede publicar quien hace la imagen para que sus clientes no tengan que triar lo mismo. Crea `evidencias/vex.openvex.json`:

```json
{
  "@context": "https://openvex.dev/ns/v0.2.0",
  "@id": "https://ejemplo.lab/vex/sc-app-mala-2026-12",
  "author": "Equipo de plataforma <plataforma@ejemplo.lab>",
  "timestamp": "2026-12-15T12:00:00Z",
  "version": 1,
  "statements": [
    {
      "vulnerability": { "name": "CVE-2026-24049" },
      "products": [ { "@id": "pkg:pypi/wheel@0.41.1" } ],
      "status": "not_affected",
      "justification": "vulnerable_code_not_in_execute_path",
      "impact_statement": "wheel solo se usa en el build para instalar dependencias; en ejecución la app nunca abre archivos .whl. Se quita en el módulo 04."
    }
  ]
}
```

| Campo | Para qué |
|---|---|
| `author`, `timestamp`, `version` | Quién lo afirma y cuándo; `version` sube cada vez que cambias el documento |
| `products` | A qué aplica: aquí, el paquete `wheel` 0.41.1 (su *purl*) |
| `status` | `not_affected`, `affected`, `fixed` o `under_investigation` |
| `justification` | Obligatoria con `not_affected`, y solo vale uno de cinco valores: `component_not_present`, `vulnerable_code_not_present`, `vulnerable_code_not_in_execute_path`, `vulnerable_code_cannot_be_controlled_by_adversary`, `inline_mitigations_already_exist` |
| `impact_statement` | El porqué, en palabras |

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --pkg-types library --severity CRITICAL,HIGH --ignore-unfixed --table-mode detailed --ignorefile evidencias/trivyignore.yaml --vex evidencias/vex.openvex.json --show-suppressed | sed -n '/^Total/p;/^Suppressed/,$p'
Total: 6 (HIGH: 6, CRITICAL: 0)
Suppressed Vulnerabilities (Total: 3)
=====================================
┌────────────┬────────────────┬──────────┬──────────────┬──────────────────────────────────────────────────────────────┬─────────────────────────────┐
│  Library   │ Vulnerability  │ Severity │    Status    │                          Statement                           │           Source            │
├────────────┼────────────────┼──────────┼──────────────┼──────────────────────────────────────────────────────────────┼─────────────────────────────┤
│ setuptools │ CVE-2024-6345  │ HIGH     │ ignored      │ setuptools solo se usa en el build para instalar             │ evidencias/trivyignore.yaml │
│            │                │          │              │ dependencias; la app no lo importa. Se quita de la imagen    │                             │
│            │                │          │              │ final con multi-stage (módulo 04).                           │                             │
│            ├────────────────┤          │              ├──────────────────────────────────────────────────────────────┤                             │
│            │ CVE-2025-47273 │          │              │ Mismo caso: PackageIndex solo se usa al instalar paquetes en │                             │
│            │                │          │              │ el build, nunca en ejecución. Se quita en el módulo 04.      │                             │
├────────────┼────────────────┤          ├──────────────┼──────────────────────────────────────────────────────────────┼─────────────────────────────┤
│ wheel      │ CVE-2026-24049 │          │ not_affected │ vulnerable_code_not_in_execute_path                          │ evidencias/vex.openvex.json │
└────────────┴────────────────┴──────────┴──────────────┴──────────────────────────────────────────────────────────────┴─────────────────────────────┘
```

Cada hallazgo suprimido dice **de qué archivo** salió la decisión y **con qué motivo**.

### Paso 7 — El mismo VEX en Grype

La ventaja de un estándar: el mismo archivo sirve en otra herramienta. Grype nombra muchos hallazgos de Python por su id de GitHub (`GHSA-…`); con `--by-cve` usa el CVE, que es el que dice el VEX:

```console
$ grype docker-archive:trabajo/sc-app-mala.tar -q --by-cve --only-fixed --vex evidencias/vex.openvex.json --show-suppressed | grep -E '^NAME|wheel'
NAME                INSTALLED          FIXED IN                                  TYPE    VULNERABILITY        SEVERITY    EPSS           RISK                        
wheel               0.41.1             0.46.2                                    python  CVE-2026-24049       High        0.4% (30th)    0.3    (suppressed by VEX)
```

Las excepciones de `trivyignore.yaml` (setuptools), en cambio, Grype no las ve: es un formato solo de Trivy.

### Paso 8 — Guarda el reporte triado y vuelve a la puerta

El reporte triado es el escaneo completo con las excepciones aplicadas. Va al paquete de evidencias junto con los dos archivos de excepciones:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --ignorefile evidencias/trivyignore.yaml --vex evidencias/vex.openvex.json --format json -o evidencias/trivy-triado.json
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --severity CRITICAL,HIGH --ignore-unfixed --ignorefile evidencias/trivyignore.yaml --vex evidencias/vex.openvex.json | grep '^Total'
Total: 1941 (HIGH: 1919, CRITICAL: 22)
Total: 6 (HIGH: 6, CRITICAL: 0)
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --severity CRITICAL,HIGH --ignore-unfixed --ignorefile evidencias/trivyignore.yaml --vex evidencias/vex.openvex.json --exit-code 1 > /dev/null
$ echo $?
1
```

La imagen **sigue sin pasar**, y está bien: triar no es arreglar. Ahora tienes la lista de trabajo exacta para el módulo 03: cambiar la base (que se lleva `linux-libc-dev` y los paquetes de Debian viejos) y subir Flask, Werkzeug, gunicorn y redis.

## Verifica

```console
$ bash exercises/02-triar/check.sh
```

Revisa que cada excepción tenga motivo (y caducidad, en el YAML), que cada declaración VEX tenga una justificación válida, que todas se refieran a hallazgos reales del reporte del 01 y que no aparezcan en `evidencias/trivy-triado.json`.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Cambia el `expired_at` de una excepción a una fecha pasada y vuelve a escanear. ¿Qué pasa?
2. ⭐⭐ Quita los `purls` de una excepción. ¿Qué riesgo tiene si mañana otro paquete de la imagen tiene el mismo CVE?
3. ⭐⭐ Escribe una plantilla que liste, de `evidencias/trivy-mala.json`, solo los paquetes de **Python** con su versión instalada y la arreglada.
4. ⭐⭐⭐ Un compañero propone una sola excepción con `id: CVE-2023-4911` para que la `glibc` no bloquee, «porque la app no usa setuid». Mira la columna `RISK` de Grype y decide qué le contestas.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Mira `Suppressed Vulnerabilities (Total: …)` antes y después.
- **2.** Una excepción sin `purls` se aplica al CVE en **cualquier** paquete.
- **3.** En la plantilla, cada objetivo tiene `.Type` (`debian`, `python-pkg`…) y cada hallazgo `.InstalledVersion` y `.FixedVersion`.
- **4.** `grep CVE-2023-4911 evidencias/grype-mala.txt` y el apartado de KEV del [00 · Conceptos](../../docs/md/00-conceptos.md).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No borres nada: `evidencias/` es el principio de tu paquete de evidencias, y el módulo 03 compara su imagen con la mala. Para borrarlo todo al terminar el taller: `bash scripts/cleanup.sh`.
