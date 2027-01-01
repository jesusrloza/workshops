# Soluciones · 02

Los archivos de excepciones de la guía están aquí: [`trivyignore.yaml`](trivyignore.yaml) y [`vex.openvex.json`](vex.openvex.json). Las cifras son de diciembre de 2026.

**1.** La excepción caducada deja de aplicarse y el hallazgo vuelve a contar. Con las dos de setuptools caducadas (`expired_at: 2026-01-31`), sin `--vex`:

```console
$ trivy image --skip-db-update -q --input trabajo/sc-app-mala.tar --pkg-types library --severity CRITICAL,HIGH --ignore-unfixed --table-mode detailed --ignorefile evidencias/viejo.yaml --show-suppressed | grep -E '^Total|^Suppressed'
Total: 9 (HIGH: 9, CRITICAL: 0)
```

Ni siquiera sale la sección `Suppressed`. Eso es lo que se busca: nadie tiene que acordarse de revisar las excepciones viejas, porque la puerta vuelve a fallar sola.

**2.** Sin `purls`, la excepción vale para ese CVE en **cualquier** paquete de la imagen. Si mañana una dependencia que sí corre en ejecución (o una copia de setuptools que la app sí importa) aparece con el mismo CVE, queda suprimida sin que nadie la haya revisado. Con `purls`, la excepción solo cubre el paquete y la versión que analizaste; al actualizar setuptools, deja de aplicar.

**3.** `.Type` filtra el objetivo; `sort -u` quita los repetidos:

```console
$ trivy convert --format template --template '{{range .}}{{if eq .Type "python-pkg"}}{{range .Vulnerabilities}}{{.PkgName}} {{.InstalledVersion}} -> {{.FixedVersion}}{{"\n"}}{{end}}{{end}}{{end}}' evidencias/trivy-mala.json | sort -u | head -n 5
Flask 2.2.2 -> 2.3.2, 2.2.5
Flask 2.2.2 -> 3.1.3
gunicorn 20.1.0 -> 22.0.0
pip 23.1.2 -> 23.3
pip 23.1.2 -> 25.3
```

**4.** No se acepta:

```console
$ grep CVE-2023-4911 evidencias/grype-mala.txt | head -n 1
libc-bin            2.36-9+deb12u1     2.36-9+deb12u3                            deb     CVE-2023-4911        High        58.4% (99th)  80.3   (kev)  
```

- Está en **KEV**: se explota de verdad, no es teórica. Muchas políticas prohíben aceptar el riesgo de algo que está en KEV.
- Su **EPSS** está en el percentil 99, y es el hallazgo con más riesgo de toda la imagen.
- **Tiene arreglo** (`2.36-9+deb12u3`): actualizar la base cuesta menos que defender la excepción.
- El argumento «la app no usa setuid» confunde la app con la imagen. La falla está en el cargador dinámico (`ld.so`) y se aprovecha a través de **cualquier** programa setuid de la imagen, y esta trae ocho:

```console
$ podman run --rm localhost/sc-app:mala find / -xdev -perm -4000 -type f
/usr/bin/umount
/usr/bin/newgrp
/usr/bin/gpasswd
/usr/bin/mount
/usr/bin/chsh
/usr/bin/passwd
/usr/bin/su
/usr/bin/chfn
```

Respuesta: se arregla en el 03 con una base actualizada. Una excepción así necesitaría como mínimo la firma de quien acepta el riesgo y una fecha de caducidad de días, no de meses.
