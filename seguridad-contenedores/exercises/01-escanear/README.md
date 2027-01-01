# 01 · Escanear una imagen

> **Objetivo:** construir la imagen mala del taller, escanearla con Trivy sin instalar nada, entender severidades y «tiene arreglo», guardar el reporte en tabla, JSON y SARIF, compararlo con Grype y dejar las bases de datos listas para trabajar sin red.

**Tiempo:** 35 min · **Conceptos:** escáner de vulnerabilidades, base de datos de vulnerabilidades, severidad, *fixed version*, `--exit-code`, JSON, SARIF, trabajo offline

> 📁 **Todos los comandos se ejecutan desde la carpeta del taller** (`seguridad-contenedores/`). Lo que generes va a dos carpetas que git ignora: `trabajo/` (la imagen exportada) y `evidencias/` (los reportes; al final del taller serán el paquete de evidencias).

> ⚠️ **Las cifras cambian con el tiempo.** Cada día se publican CVE nuevos y se arreglan otros, así que al repetir este ejercicio verás otros números (y quizá otros CVE). Las salidas de esta guía son reales, de diciembre de 2026. El `check.sh` no depende de ningún número: revisa que los reportes existan y tengan el formato pedido.

## Antes de empezar

```console
$ bash exercises/01-escanear/check.sh --pre
```

Revisa que tengas Podman, espacio en disco (las dos bases de datos ocupan unos 6 GB) y que no quede una imagen exportada de un intento anterior.

## Pasos

### Paso 1 — Construye la imagen mala

La app es la misma `lab-app` del taller de Podman (ejercicio 06), pero empaquetada **mal a propósito**. Lee [`lab-app/Containerfile`](../../lab-app/Containerfile):

```dockerfile
FROM docker.io/library/python:3.11.4-slim-bookworm
LABEL org.opencontainers.image.title="sc-app" lab="seguridad-contenedores"
WORKDIR /app
# Copia TODO el contexto, .env incluido
COPY . .
# Borrar el .env aquí no sirve: sigue en la capa del COPY anterior
RUN pip install --no-cache-dir -r requirements.txt && rm -f .env
EXPOSE 5000
CMD ["gunicorn", "--bind", "[::]:5000", "--workers", "2", "app:app"]
```

| Problema | Dónde | Se arregla en |
|---|---|---|
| Imagen base de julio de 2023, sin actualizar | `FROM …:3.11.4-slim-bookworm` | 03 |
| Dependencias de 2022 con vulnerabilidades conocidas | [`lab-app/requirements.txt`](../../lab-app/requirements.txt) | 03 |
| Un secreto (sintético) dentro de una capa | `COPY . .` copia `.env`; el `rm` no lo saca de la capa | 04 |
| Corre como root | no hay `USER` | 04 |
| Herramientas de build en la imagen final (pip, setuptools, wheel) | una sola etapa | 04 |

```console
$ podman build -t localhost/sc-app:mala lab-app
STEP 1/7: FROM docker.io/library/python:3.11.4-slim-bookworm
STEP 2/7: LABEL org.opencontainers.image.title="sc-app" lab="seguridad-contenedores"
STEP 3/7: WORKDIR /app
STEP 4/7: COPY . .
STEP 5/7: RUN pip install --no-cache-dir -r requirements.txt && rm -f .env
STEP 6/7: EXPOSE 5000
STEP 7/7: CMD ["gunicorn", "--bind", "[::]:5000", "--workers", "2", "app:app"]
COMMIT localhost/sc-app:mala
Successfully tagged localhost/sc-app:mala
$ podman run --rm localhost/sc-app:mala id
uid=0(root) gid=0(root) groups=0(root)
```

Funciona, y corre como root. Nada en el build te avisa de lo demás: para eso está el escáner.

### Paso 2 — Exporta la imagen a un archivo

Trivy y Grype van a correr **dentro de contenedores**, y desde ahí no ven las imágenes que guarda tu Podman. La forma más simple de pasárselas es un archivo:

```console
$ mkdir -p trabajo evidencias
$ podman save -o trabajo/sc-app-mala.tar localhost/sc-app:mala
$ ls -lh trabajo/sc-app-mala.tar
-rw-r--r-- 1 alumno alumno 170M Dec 15 22:09 trabajo/sc-app-mala.tar
```

> 💡 La otra forma es darle al escáner el *socket* de Podman (`podman system service`), pero eso necesita un servicio de systemd. Con el archivo, el escáner no tiene ningún acceso a tu Podman.

### Paso 3 — Descarga la base de datos de Trivy (una sola vez)

Un escáner no «descubre» vulnerabilidades: lee qué paquetes y versiones hay en la imagen y los compara con una **base de datos** de vulnerabilidades conocidas. Esa base se descarga y se guarda en un volumen, `sc-cache`, para usarla después sin red:

```console
$ podman run --rm -v sc-cache:/root/.cache docker.io/aquasec/trivy:0.77.0 image --download-db-only --no-progress
INFO	[vulndb] Need to update DB
INFO	[vulndb] Downloading vulnerability DB...
INFO	[vulndb] Downloading artifact...	repo="mirror.gcr.io/aquasec/trivy-db:2"
INFO	[vulndb] Artifact successfully downloaded	repo="mirror.gcr.io/aquasec/trivy-db:2"
```

```anatomia
podman run --rm -v sc-cache:/root/.cache docker.io/aquasec/trivy:0.77.0 image --download-db-only --no-progress
-v sc-cache:/root/.cache → un volumen con nombre donde Trivy guarda su caché; sobrevive al `--rm`, así que la base se descarga una vez
docker.io/aquasec/trivy:0.77.0 → la imagen oficial de Trivy, con la versión **fija**: otra versión puede cambiar las salidas
image → el subcomando: escanear imágenes de contenedor (también hay `fs`, `repo`, `sbom`…)
--download-db-only → solo descarga la base de datos y termina, sin escanear nada
--no-progress → sin barra de progreso (para guardar la salida o usarla en scripts)
```

La descarga son unos 150 MB, pero descomprimida ocupa **1.9 GB**. Las fechas de las líneas `INFO` se omiten en esta guía.

### Paso 4 — El primer escaneo

```console
$ podman run --rm --network none -v sc-cache:/root/.cache -v "$PWD":/work:z -w /work docker.io/aquasec/trivy:0.77.0 image --skip-db-update --input trabajo/sc-app-mala.tar > evidencias/trivy-mala.txt
INFO	[vuln] Vulnerability scanning is enabled
INFO	[secret] Secret scanning is enabled
INFO	Detected OS	family="debian" version="12.1"
INFO	[debian] Detecting vulnerabilities...	os_version="12" pkg_num=113
INFO	Number of language-specific files	num=1
INFO	[python-pkg] Detecting vulnerabilities...
WARN	Using severities from other vendors for some vulnerabilities.
```

```anatomia
podman run --rm --network none -v sc-cache:/root/.cache -v "$PWD":/work:z -w /work docker.io/aquasec/trivy:0.77.0 image --skip-db-update --input trabajo/sc-app-mala.tar
--network none → el contenedor no tiene red: es la prueba de que el escaneo funciona **offline**
-v "$PWD":/work:z → monta la carpeta actual en `/work` para que Trivy vea el `.tar` (`:z` ajusta la etiqueta de SELinux en Fedora/RHEL; en Ubuntu no hace nada)
-w /work → trabaja dentro de esa carpeta, así las rutas relativas (`trabajo/…`) funcionan igual que en tu terminal
--skip-db-update → no intenta actualizar la base de datos: usa la del volumen
--input trabajo/sc-app-mala.tar → escanea una imagen guardada en un archivo, no una de un registry
```

La tabla es enorme. Mira el principio (el resumen por objetivo) y las líneas `Total`:

```console
$ head -n 9 evidencias/trivy-mala.txt

Report Summary

┌───────────────────────────────────────────────────────────────────────────────┬────────────┬─────────────────┬─────────┐
│                                    Target                                     │    Type    │ Vulnerabilities │ Secrets │
├───────────────────────────────────────────────────────────────────────────────┼────────────┼─────────────────┼─────────┤
│ trabajo/sc-app-mala.tar (debian 12.1)                                         │   debian   │      12193      │    -    │
├───────────────────────────────────────────────────────────────────────────────┼────────────┼─────────────────┼─────────┤
│ usr/local/lib/python3.11/site-packages/Flask-2.2.2.dist-info/METADATA         │ python-pkg │        2        │    -    │
$ grep '^Total' evidencias/trivy-mala.txt
Total: 12193 (UNKNOWN: 68, LOW: 1571, MEDIUM: 8431, HIGH: 2097, CRITICAL: 26)
Total: 28 (UNKNOWN: 0, LOW: 4, MEDIUM: 15, HIGH: 9, CRITICAL: 0)
```

Trivy escanea dos cosas por separado:

- **Paquetes del sistema operativo** (`debian`): lo que instaló `apt` en la imagen base. 12 193 hallazgos.
- **Paquetes del lenguaje** (`python-pkg`): lo que instaló `pip`. 28 hallazgos.

¿Doce mil? Parece imposible de arreglar. En el ejercicio 02 verás que casi todos salen de **un solo paquete** que ni siquiera aplica a un contenedor.

### Paso 5 — Un atajo para no escribir todo eso

El script [`scripts/herramientas.sh`](../../scripts/herramientas.sh) define dos funciones de bash, `trivy` y `grype`, con las mismas opciones del paso 4 (sin red, con el volumen y la carpeta actual):

```console
$ source scripts/herramientas.sh
$ type trivy
trivy is a function
trivy () 
{ 
    podman run --rm --network none -v sc-cache:/root/.cache -v "$PWD":/work:z -w /work "$SC_TRIVY" "$@"
}
```

> 🐚 **Shell · `source` y funciones:** `source` ejecuta el archivo **en tu shell actual**, así que las funciones que define quedan disponibles hasta que cierres la terminal. `"$@"` son todos los argumentos que le pases a la función, tal cual. Si abres otra terminal, vuelve a hacer `source`.

> 🔁 **Si ya usas Trivy instalado en tu máquina:** los comandos de la guía son los mismos; solo cambia que aquí `trivy` es un contenedor.

### Paso 6 — Severidades y «tiene arreglo»

Cada vulnerabilidad trae una **severidad** (`CRITICAL`, `HIGH`, `MEDIUM`, `LOW`, `UNKNOWN`) y un **estado**: si el proveedor del paquete ya publicó una versión arreglada, la columna *Fixed Version* dice cuál. Las dos opciones que más se usan en una auditoría:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --severity CRITICAL,HIGH --ignore-unfixed | grep '^Total'
Total: 1941 (HIGH: 1919, CRITICAL: 22)
Total: 9 (HIGH: 9, CRITICAL: 0)
```

```anatomia
trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --severity CRITICAL,HIGH --ignore-unfixed
-q → silencioso: sin las líneas `INFO` (solo el reporte)
--severity CRITICAL,HIGH → muestra solo esas severidades
--ignore-unfixed → oculta lo que **todavía no tiene arreglo**: si no hay versión nueva, no puedes actualizar, y eso se trata aparte
```

¿Por qué importa «tiene arreglo»? Porque es **accionable**: basta con actualizar el paquete o la imagen base. Por eso la regla de este taller (y de muchas áreas de seguridad) es: **la imagen no pasa si tiene vulnerabilidades CRITICAL o HIGH con arreglo disponible.**

### Paso 7 — La puerta: que el escáner falle

Un script (o un pipeline de CI) no lee tablas: mira el **código de salida**. Con `--exit-code 1`, Trivy sale con 1 si encuentra algo que pase los filtros:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --severity CRITICAL,HIGH --ignore-unfixed --exit-code 1 > /dev/null
$ echo $?
1
```

Esa es, en una línea, la puerta de auditoría del módulo 09. Hoy la imagen no la pasa.

### Paso 8 — Guarda el reporte en JSON y en SARIF

La tabla es para personas. Para guardar evidencias o procesarlas con otras herramientas, se usan formatos estructurados:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --format json -o evidencias/trivy-mala.json
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --format sarif -o evidencias/trivy-mala.sarif
$ ls -lh evidencias/
total 150M
-rw-r--r-- 1 alumno alumno 74M Dec 15 22:09 trivy-mala.json
-rw-r--r-- 1 alumno alumno 66M Dec 15 22:09 trivy-mala.sarif
-rw-rw-r-- 1 alumno alumno 11M Dec 15 22:09 trivy-mala.txt
$ head -n 10 evidencias/trivy-mala.json
{
  "SchemaVersion": 2,
  "Trivy": {
    "Version": "0.77.0"
  },
  "ReportID": "01a27d0a-c2fa-7857-980e-3a1d43c8eed0",
  "CreatedAt": "2026-12-16T04:09:47.00255075Z",
  "ArtifactID": "sha256:25a653084b1c8e678fe0fb7a41bf98d93944547dec4b17a420a3bb8fb986898e",
  "ArtifactName": "trabajo/sc-app-mala.tar",
  "ArtifactType": "container_image",
```

| Formato | Para qué |
|---|---|
| `table` (por defecto) | Leerlo en la terminal |
| `json` | El reporte completo: versión del escáner, fecha, imagen y cada hallazgo con su CVSS, enlaces y fechas. Es la **evidencia** que se archiva, y lo que lee el ejercicio 02 |
| `sarif` | Formato estándar de resultados de análisis (*Static Analysis Results Interchange Format*). Lo entienden GitHub (pestaña *Security*), GitLab y muchos editores |

> 💡 El JSON dice **qué versión de Trivy** lo generó y **cuándo**. Un auditor lo necesita: el mismo escaneo, otro día, da otro resultado.

### Paso 9 — Una segunda opinión: Grype

Cada escáner tiene su propia base de datos y sus propias reglas. Grype (de Anchore) también guarda su base en `sc-cache`, en otra carpeta:

```console
$ podman run --rm -v sc-cache:/.cache docker.io/anchore/grype:v0.122.1 db update
Vulnerability database updated to latest version!
$ grype docker-archive:trabajo/sc-app-mala.tar -q -o table=evidencias/grype-mala.txt -o json=evidencias/grype-mala.json
$ head -n 4 evidencias/grype-mala.txt
NAME                INSTALLED          FIXED IN                                  TYPE    VULNERABILITY        SEVERITY    EPSS          RISK          
libc-bin            2.36-9+deb12u1     2.36-9+deb12u3                            deb     CVE-2023-4911        High        58.4% (99th)  80.3   (kev)  
libc-dev-bin        2.36-9+deb12u1     2.36-9+deb12u3                            deb     CVE-2023-4911        High        58.4% (99th)  80.3   (kev)  
libc6               2.36-9+deb12u1     2.36-9+deb12u3                            deb     CVE-2023-4911        High        58.4% (99th)  80.3   (kev)  
```

```anatomia
grype docker-archive:trabajo/sc-app-mala.tar -q -o table=evidencias/grype-mala.txt -o json=evidencias/grype-mala.json
docker-archive: → de dónde sale la imagen: un `.tar` hecho con `podman save` (también acepta `oci-archive:`, `dir:`, `registry:`…)
-q → silencioso
-o table=evidencias/grype-mala.txt → un formato y el archivo donde escribirlo
-o json=evidencias/grype-mala.json → se puede repetir: un solo escaneo, dos reportes
```

Grype ordena por **riesgo** y trae dos columnas que Trivy no muestra en la tabla: **EPSS** (probabilidad de que se explote en los próximos 30 días) y la marca **`(kev)`**: está en el catálogo de vulnerabilidades **explotadas de verdad**. CVE-2023-4911 (*Looney Tunables*, en la `glibc`) es la primera de la lista, aunque su severidad sea «solo» High. Lo verás en el [00 · Conceptos](../../docs/md/00-conceptos.md#cvss-epss-y-kev-tres-preguntas-distintas).

Compara cuántos hallazgos da cada uno:

```console
$ tail -n +2 evidencias/grype-mala.txt | wc -l
921
$ tail -n +2 evidencias/grype-mala.txt | awk '{print $1}' | sort | uniq -c | sort -rn | head -n 3
     80 python
     59 openssl
     59 libssl3
$ grep linux-libc-dev evidencias/grype-mala.txt | wc -l
0
```

Trivy: 12 221. Grype: 921. Las dos diferencias grandes:

- **`linux-libc-dev`**: Trivy le cuenta más de 11 000 CVE; Grype, ninguno. Lo resuelves en el ejercicio 02.
- **`python`** (tipo `binary`): Grype reconoce el **intérprete de Python** compilado en `/usr/local/bin` y le encuentra 80 CVE. Trivy no lo detecta, porque no viene de un paquete de Debian.

Ningún escáner es «el correcto». Por eso un área de seguridad fija **uno** como referencia para la puerta (en este taller, Trivy) y usa otro para contrastar.

### Paso 10 — Trabajar sin red

Todo lo que hiciste desde el paso 4 corrió con `--network none`. El reparto queda así:

| | Con red (una vez, o cada día) | Sin red (siempre) |
|---|---|---|
| Trivy | `… image --download-db-only` | `trivy image --skip-db-update …` |
| Grype | `… db update` | `grype …` (la función pone `GRYPE_DB_AUTO_UPDATE=false`) |

¿Cuánto ocupa el volumen?

```console
$ podman system df -v | grep -E 'VOLUME NAME|sc-cache'
VOLUME NAME            LINKS       SIZE
sc-cache               0           5.86GB
```

Unos 1.9 GB de Trivy y 3.6 GB de Grype. Para un taller sin internet, quien lo imparte descarga las dos bases antes (ver la [guía del facilitador](../../docs/md/facilitador.md)).

> ⚠️ **Una base vieja no avisa de los CVE nuevos.** Sin red, escaneas contra la foto del día en que la descargaste. En un pipeline real, la base se actualiza cada día. Grype, además, se niega a usar una base de más de 5 días; la función `grype` lo desactiva con `GRYPE_DB_VALIDATE_AGE=false`, solo para el taller.

## Verifica

Deja `evidencias/trivy-mala.json`, `evidencias/trivy-mala.sarif` y `evidencias/grype-mala.json`:

```console
$ bash exercises/01-escanear/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Escanea `docker.io/library/python:3.13-alpine` (la usaste en el taller de Podman). ¿Cuántas CRITICAL y HIGH con arreglo tiene?
2. ⭐⭐ Trivy también busca **secretos**, y la imagen trae un `.env` con una contraseña. ¿Lo encontró? Mira la columna *Secrets* del resumen.
3. ⭐⭐ ¿Cuántos hallazgos de Grype están en el catálogo KEV? Búscalo en `evidencias/grype-mala.json`.
4. ⭐⭐⭐ Haz que Trivy escriba la tabla **solo** con lo que bloquea la puerta (CRITICAL y HIGH con arreglo) de los paquetes de Python, sin el resumen de arriba.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Primero `podman save`, luego el mismo `trivy image … --severity … --ignore-unfixed`. Ojo: `podman save` no sobrescribe un archivo que ya existe.
- **2.** `grep -A3 'Report Summary' evidencias/trivy-mala.txt` y piensa qué patrones busca un detector de secretos.
- **3.** En la tabla, la marca `(kev)` de la columna `RISK`; en el JSON, el campo `knownExploited`. Cuenta filas, pero fíjate también en cuántos CVE **distintos** son.
- **4.** `trivy image --help | grep -E 'pkg-types|table-mode'`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No borres nada: el ejercicio 02 usa la imagen exportada y los reportes de `evidencias/`. Si quieres repetir este ejercicio desde cero, borra antes el archivo exportado (`rm trabajo/sc-app-mala.tar`).
