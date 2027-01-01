# Troubleshooting

> Problemas frecuentes y cómo resolverlos. Antes de nada: `bash scripts/doctor.sh` y `bash exercises/NN-*/check.sh --pre`.

## `podman save`: «docker-archive doesn't support modifying existing images»

```text
Error: docker-archive doesn't support modifying existing images
```

**Causa:** el archivo `.tar` ya existe (de un intento anterior) y `podman save` no lo sobrescribe.

**Solución:** bórralo y vuelve a exportar: `rm trabajo/sc-app-mala.tar`.

## `bash: trivy: command not found`

**Causa:** las funciones `trivy` y `grype` viven en tu shell; en una terminal nueva no existen.

**Solución:** `source scripts/herramientas.sh` desde la carpeta del taller.

## Trivy sin red falla al empezar, al intentar descargar la base

**Causa:** falta `--skip-db-update`. La base de Trivy trae una fecha de «próxima actualización» (un día después de publicarse); pasada esa fecha, Trivy intenta descargarla otra vez antes de escanear, y con `--network none` no puede.

**Solución:** añade `--skip-db-update`. Si la base no existe todavía, descárgala con red (ejercicio 01, paso 3).

## Grype: «the vulnerability database was built N days ago (max allowed age is 5 days)»

**Causa:** Grype no usa una base de más de 5 días.

**Solución:** con red, `podman run --rm -v sc-cache:/.cache docker.io/anchore/grype:v0.122.1 db update`. En un taller sin red, la función `grype` ya pone `GRYPE_DB_VALIDATE_AGE=false`.

## Trivy o Grype no encuentran el archivo (`no such file or directory`) en Fedora o RHEL

**Causa:** SELinux no deja al contenedor leer tu carpeta si el volumen no lleva etiqueta.

**Solución:** la función ya monta con `:z`. Si escribes el `podman run` a mano, añade `:z` a `-v "$PWD":/work`.

## Mis números no coinciden con los de la guía

**Es normal.** Cada día se publican CVE nuevos y se arreglan otros; la guía es de diciembre de 2026. Los `check.sh` no dependen de los números.

## `--vex` no suprime nada en Grype

**Causa:** Grype nombra muchos hallazgos de Python por su id de GitHub (`GHSA-…`) y el VEX dice `CVE-…`.

**Solución:** añade `--by-cve`.
