# Soluciones · 01

Las cifras son de diciembre de 2026: las tuyas serán otras.

**1.** Exporta la imagen y escanéala igual que la mala:

```console
$ podman save -o trabajo/python-alpine.tar docker.io/library/python:3.13-alpine
$ trivy image --skip-db-update -q --input trabajo/python-alpine.tar --severity CRITICAL,HIGH --ignore-unfixed | grep '^Total'
Total: 10 (HIGH: 10, CRITICAL: 0)
Total: 5 (HIGH: 5, CRITICAL: 0)
$ rm trabajo/python-alpine.tar
```

Una imagen oficial de noviembre de 2026 tampoco sale limpia: 10 HIGH con arreglo en Alpine 3.24.4 y 5 en paquetes de Python. Una imagen base envejece desde el día en que se publica; eso es el módulo 03.

**2.** No. La columna *Secrets* sale con `-` y el JSON no tiene ninguna sección `Secrets`:

```console
$ grep -c '"Secrets"' evidencias/trivy-mala.json
0
```

El detector de secretos busca **formatos conocidos** (claves de AWS, tokens de GitHub, llaves privadas…), y `DB_PASSWORD=sc-lab-…` no se parece a ninguno. Que un escáner no encuentre un secreto no prueba que no esté: en el módulo 04 lo buscas en las capas.

**3.** Cuatro filas, pero un solo CVE (la misma `glibc` en cuatro paquetes):

```console
$ grep -c '(kev)' evidencias/grype-mala.txt
4
$ grep '(kev)' evidencias/grype-mala.txt | awk '{print $5}' | sort -u
CVE-2023-4911
```

En el JSON, cada hallazgo trae `vulnerability.knownExploited` con la entrada del catálogo KEV (fecha en que se añadió, acción requerida, fecha límite).

**4.** `--pkg-types library` deja solo los paquetes del lenguaje y `--table-mode detailed` quita el resumen:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --pkg-types library --severity CRITICAL,HIGH --ignore-unfixed --table-mode detailed
```

Es la tabla con la que empieza el ejercicio 02.
