# 12 · Reto final: de cero a servicio en producción

> **Objetivo:** juntar todo lo aprendido **sin** guía paso a paso. Solo tienes los requisitos y un `check.sh` que te dice qué falta.

**Tiempo:** 45–90 min · **Dificultad:** ⭐⭐⭐ · **Usa:** Containerfile (06), volúmenes (05), pods (08), Kube YAML (09), Quadlet (11)

## Antes de empezar

```console
$ bash exercises/12-reto-final/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## El encargo

Tu equipo quiere desplegar la app del lab en un servidor pequeño con Podman. Los requisitos:

### 1. Imagen propia versionada
- Construye `localhost/lab-final-app:1.0` a partir de un Containerfile **en esta carpeta** (`exercises/12-reto-final/Containerfile`) que use como base `localhost/lab-app:1.0` (o el Containerfile del 06, como prefieras).
- La imagen debe definir la variable de entorno `APP_VERSION=1.0` y el label `lab=podman-lab`.
- No debe correr como root.

### 2. Stack declarativo
- Escribe `exercises/12-reto-final/lab-final.yaml` (Kubernetes YAML) con:
  - Un pod llamado **`lab-final`** con dos contenedores: **`redis`** y **`app`**.
  - Redis guardando sus datos en un PVC llamado **`lab-final-data`** (con `--appendonly yes`).
  - La app publicada en el puerto **5080** del host.
  - La app con `APP_COLOR` = el color que quieras, definido en un **ConfigMap** `lab-final-config`.

### 3. Servicio del sistema
- Despliégalo con un Quadlet **`lab-final.kube`** en `~/.config/containers/systemd/`.
- El servicio `lab-final.service` debe estar activo.

### 4. Resiliencia
- Las visitas deben **sobrevivir** a un `systemctl --user restart lab-final.service`.

## Verifica

```console
$ bash exercises/12-reto-final/check.sh
```

Ve cumpliendo los puntos en orden; el script te dice cuál falla y te da una pista.

## Pistas (ábrelas solo si te atascas)

<details>
<summary>Pista 1 — Containerfile</summary>

Basta con 4 líneas: `FROM`, `ENV`, `LABEL`… y el `USER` ya viene heredado de la base.

</details>

<details>
<summary>Pista 2 — YAML</summary>

Parte de `exercises/09-kube-yaml/lab-kube.yaml` y renombra. Los nombres de los contenedores en Podman serán `lab-final-redis` y `lab-final-app`.

</details>

<details>
<summary>Pista 3 — Quadlet</summary>

Copia el patrón de `exercises/11-quadlet-systemd/quadlet/lab-kube.kube`. La clave `Yaml=` puede ser una ruta absoluta a tu carpeta del lab.

</details>

La solución completa está en [`solution/`](solution/README.md).

## Limpieza

```console
$ systemctl --user stop lab-final.service
$ rm ~/.config/containers/systemd/lab-final.kube
$ systemctl --user daemon-reload
$ podman volume rm lab-final-data
$ podman rmi localhost/lab-final-app:1.0
```

## ¿Y ahora qué?

- 🔐 **Secrets:** `podman secret create` y `Secret=` en Quadlet.
- 🏗️ **Registries:** sube tu imagen a quay.io o ghcr.io con `podman login` + `podman push`.
- 🖥️ **Podman Desktop:** interfaz gráfica para todo lo anterior.
- ☸️ **Kubernetes:** prueba tu YAML en `kind` o `minikube` (con `KIND_EXPERIMENTAL_PROVIDER=podman`).
- 📦 **Toolbox / Distrobox:** entornos de desarrollo en contenedores, construidos sobre Podman.
