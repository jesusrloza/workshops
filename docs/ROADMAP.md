# Roadmap

Talleres que pueden seguir el formato del [taller de Podman](../podman/README.md): ejercicios guiados, salida esperada, `check.sh` (y `check.sh --pre`), retos con dificultad y pistas, soluciones, limpieza y una prueba automática de punta a punta.

> Esto es una lista viva, no un compromiso. El orden refleja las prioridades actuales: **seguridad de contenedores** primero; después **observabilidad**.

## Criterios para que una idea se convierta en taller

1. **Se aprende con las manos:** hay comandos que ejecutar y un resultado observable.
2. **Se puede verificar con un script:** `check.sh` comprueba el estado (un archivo, un proceso, una respuesta HTTP, un reporte…).
3. **Corre en una laptop**, sin cuentas de pago ni hardware especial.
4. **Funciona offline** después de una descarga inicial (imágenes, bases de datos de vulnerabilidades, binarios), como el de Podman tras el `pull`.
5. **Herramientas libres (FOSS) por preferencia.** No es excluyente, pero se elige software libre cuando existe una opción madura. La licencia de cada herramienta se indica en el taller.
6. **Tiene un hilo conductor:** una app o un escenario que crece de ejercicio en ejercicio (en Podman: `lab-app` + Redis).
7. **Se puede limpiar:** todo lo que crea lleva un prefijo reconocible (`lab-`).

## Plan por fases

| Fase | Qué | Por qué en este orden | Esfuerzo |
|---|---|---|---|
| **0 · Base común** ✅ | Sacar las herramientas del taller de Podman a una carpeta compartida y probar el ejercicio 11 en una VM | Los tres talleres siguientes las reutilizan; hacerlo una vez evita copiar y divergir | Medio |
| **1 · Seguridad de contenedores** | Taller completo | Prioridad alta: endurecer imágenes y preparar evidencias de seguridad | Alto |
| **2 · Redes Linux** ✅ | Taller completo | Objetivo personal de alta importancia: dominar redes y firewalls desde las bases | Alto |
| **3 · Seguridad de redes** ✅ | Taller completo | Continúa Redes Linux: firewall, VPN, IDS y análisis de tráfico | Alto |
| **4 · FortiGate + FortiAnalyzer** | Solo documentado por ahora | Firewall y análisis de logs muy extendidos en empresas; necesita los dos talleres de redes | Alto |
| **5 · Observabilidad de contenedores** | Taller completo | Prioridad media-alta; reutiliza la app y las imágenes endurecidas de la fase 1 | Alto |
| **6 · Bash y systemd** | Taller completo | Fundamentos que hoy el taller de Podman toca de pasada (00b y 11) | Medio |
| **7 · AWS en local (AWS Emulator)** | Exploración y, si pasa, taller | La herramienta salió en noviembre de 2026: conviene dejarla madurar unos meses | Medio |
| **8 · n8n: automatización** | Taller completo, diseño aprobado | Termina en un servicio que se puede ofrecer: consultoría e implantación de automatizaciones | Alto |
| **9 · Rust** | Serie de tres talleres; el primero disponible | Lo piden quienes programan en TS y Python: migrar piezas lentas o inseguras, binarios únicos, WebAssembly | Alto |
| **10 · Ingeniería con agentes** | Serie de tres talleres, el primero disponible, el segundo en construcción | Programar con agentes sin perder el control: verificar con pruebas, decidir arquitectura, lenguaje y costo, y explicarlo bien | Alto |
| **11 · HTML efectivo con agentes** | Taller completo y un catálogo-chuleta (ya disponible) | **Prioridad alta, sin requisitos:** pedirle al agente páginas que se leen (planes, revisiones, diagramas, explicadores, editores). Mejora cómo hacemos las guías y los diagramas de todos los talleres | Medio |
| **12 · Fábrica de software con agentes** | Taller completo, en construcción (00–03) | **Prioridad alta:** el día a día cuando los agentes escriben y revisan casi todo: qué escribe la persona, qué revisa y cómo se monta y se mide la fábrica. Necesita la 10a y la 11 | Alto |
| **13 · Skills que valen la pena** ✅ | Guía breve, disponible | Los skills para agentes que más aprecia la comunidad, probados con y sin: qué hacen, cómo se instalan y cuándo usarlos. Sin requisitos | Bajo |
| Después | Kubernetes local, CI/CD, Git… | Ver [más ideas](#más-ideas) | — |

**Sobre el orden.** Los talleres dependen unos de otros para *cursarse*, no para *construirse*:

```text
Podman ─► Seguridad de contenedores
Podman (01–02) ─► Redes Linux ─► Seguridad de redes ─► FortiGate + FortiAnalyzer
Podman ─► Observabilidad          Podman ─► AWS en local          Bash y systemd: sin requisitos
Fundamentos de Rust ─► Rust en producción (+ Podman) ─► Rust e IA
HTML efectivo con agentes: sin requisitos; lo enlazan los talleres de agentes (10a–c)
```

Por eso se pueden construir en cualquier orden. La fase 11 va primero (decidido el 18-12-2026), antes de cerrar el 03 y el 04 de la fase 1: lo que se aprenda ahí se aplica a esos módulos. La fase 0 y Redes Linux (fase 2) ya están hechas.

La exploración de la fase 7 (1–2 días) puede hacerse en paralelo en cualquier momento: no bloquea nada.

### Cómo se construye cada taller

Las mismas subfases para todos, que son las que funcionaron en la v2 de Podman:

1. **Exploración:** instalar las herramientas en una VM limpia, fijar versiones, medir descargas y comprobar qué funciona offline y en modo rootless.
2. **Diseño:** temario, hilo conductor, qué verifica cada `check.sh` y qué necesita cada `--pre`. Se revisa antes de escribir.
3. **Módulos:** guía, `check.sh`, retos con pistas, soluciones y limpieza. El glosario crece con el taller.
4. **Prueba:** `test-workshop.py` en una VM limpia, de punta a punta, y revisión de lo que encuentre.
5. **Piloto:** impartirlo una vez, apuntar tiempos reales en la guía del facilitador y escribir su revisión en `docs/revisiones/`.

---

## Fase 0 · Base común

> ✅ **Hecha** (diciembre de 2026): `_shared/` con el generador, la librería de `check.sh`, el probador, la plantilla (`new-workshop.sh`) y la portada global. Queda pendiente probar el ejercicio 11 de Podman en una VM.

- **Herramientas compartidas en `_shared/`:**
  - `build-docs.py`, parametrizado por taller (título, icono, grupos de navegación);
  - `lib.sh`, con `check` y los ayudantes de `--pre`;
  - `test-workshop.py`;
  - `app.js`, `style.css` y los iconos SVG;
  - el motor del glosario (cada taller tiene su propio `glosario.md`).
- **Plantilla de taller:** `scripts/new-workshop.sh NOMBRE` crea el esqueleto: README, conceptos, glosario, cheat sheet, guía del facilitador, un ejercicio de ejemplo con `check.sh` y `--pre`.
- **Portada global:** un `index.html` en la raíz que liste los talleres y el progreso de cada uno.
- **Pendiente de Podman:** ejecutar el 11 (y el 12 con su solución) con `test-workshop.py` en una VM.

## Fase 1 · 🔐 Seguridad de contenedores

**Estado:** en construcción, en `seguridad-contenedores/`. Hechos: del 00 al 02.

**Requisito:** el taller de Podman, o saber construir y correr imágenes (ejercicios 05, 06 y 11). **Duración:** 4–5 h en 2 sesiones.

**Hilo conductor:** una imagen de `lab-app` **deliberadamente mala** —imagen base vieja con CVEs, corre como root, un secreto dentro de una capa, `curl | sh` en el build— que se va endureciendo módulo a módulo hasta pasar una "puerta de auditoría". El taller termina con un **paquete de evidencias** como el que pediría un área de ciberseguridad.

| # | Módulo | Herramientas (licencia) | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos: CVE, CVSS, EPSS, KEV, SBOM, VEX, cadena de suministro; qué pide un auditor | — | — |
| 01 | Escanear una imagen: severidades, "tiene arreglo", formatos (tabla, JSON, SARIF); base de datos offline | Trivy (Apache 2.0), Grype (Apache 2.0) para comparar | El reporte existe y tiene el formato pedido |
| 02 | Leer y triar un reporte: falsos positivos, excepciones **justificadas** (`.trivyignore`, OpenVEX) | Trivy, OpenVEX | Cada excepción tiene justificación |
| 03 | Elegir la imagen base: `python`, `-slim`, `-alpine`, distroless, UBI micro; fijar por digest | Podman | Menos CVEs que la imagen inicial; `FROM` con digest |
| 04 | Containerfile seguro: linter, sin root, multi-stage, secretos que se quedan en las capas (y cómo encontrarlos) | Hadolint (GPL-3.0), Trivy `--scanners secret` / Gitleaks (MIT), Dockle (Apache 2.0) | Linter limpio; ningún secreto en la imagen |
| 05 | SBOM: generarlo, escanearlo y adjuntarlo | Syft (Apache 2.0), Trivy, formatos CycloneDX y SPDX | SBOM válido junto a la imagen |
| 06 | Firmar y verificar imágenes en un registry local; política de Podman que rechaza imágenes sin firma | cosign (Apache 2.0), firmas sigstore nativas de Podman, registry `distribution` (Apache 2.0) | La firma se verifica; una imagen sin firmar se rechaza |
| 07 | Correr con el mínimo privilegio: rootless, `--cap-drop ALL`, `--read-only`, `no-new-privileges`, seccomp, SELinux, límites | Podman, Quadlet (`DropCapability=`, `ReadOnly=`, `NoNewPrivileges=`) | `podman inspect` muestra cada medida aplicada |
| 08 | Secretos en tiempo de ejecución, nunca en la imagen ni en variables de entorno a la vista | `podman secret`, Quadlet `Secret=` | La app lee el secreto; no aparece en `inspect` |
| 09 | La puerta de auditoría: un script que falla si hay CRITICAL/HIGH con arreglo, secretos, root o falta firma o SBOM | Bash + todo lo anterior | La imagen final pasa la puerta |
| 10 | Reto final: entregar el paquete de evidencias de una imagen nueva | — | Reporte, SBOM, firma, excepciones y configuración de ejecución |

**Evidencias (decidido el 15-12-2026):** Trivy con umbral CRITICAL/HIGH con arreglo, SBOM en CycloneDX, excepciones justificadas (OpenVEX o `.trivyignore` con motivo) y firma con cosign.

**Offline:** las bases de datos de Trivy y Grype se descargan una vez (`trivy image --download-db-only`) y luego se usan con `--skip-db-update`. Hay que medir su tamaño en la exploración e incluirlas en la preparación del facilitador.

## Fase 2 · 🌐 Redes Linux ✅

Primer taller de una serie de dos (el segundo es Seguridad de redes, fase 3). Va de las bases (capas, direcciones, subredes) hasta temas avanzados (VLANs a mano, OSPF, rendimiento y diagnóstico).

**Requisito:** recomendado el taller de Podman 01–02. El módulo 00b enseña lo mínimo de Podman para seguir. **Duración:** ~10 h en 3 sesiones. **Sin `sudo`:** todo corre en contenedores rootless.

**El laboratorio.** Cada equipo de la red es un contenedor de Podman con su propio *network namespace*. Todos usan una imagen `localhost/rl-net:1` (Alpine; prefijo `rl-` para que el cleanup de Podman no la borre) que trae `ip`, `nft`, `tcpdump`, `dig`, `dnsmasq`, FRR, `iperf3`, etc. Se construye una sola vez; después todo funciona offline. Las redes de Podman hacen de switches, y un contenedor con `ip_forward` hace de router.

**Hilo conductor:** la red de una oficina que crece de módulo a módulo:

```text
         oficina-lan 10.10.1.0/24              dmz 10.10.2.0/24
  [pc1] [pc2] [pc3] ──┤                 ┌── [srv: web, HTTPS, DNS oficina.lab]
                     └── [router] ─────┘
                 DHCP + resolvedor DNS + NAT (nftables)
                         │ isp 198.51.100.0/24 (internet simulada, offline)
                       [web: web + DNS ejemplo.org]
         (bloque 4: sede2 10.20.0.0/16 ── [router2] con OSPF)
```

Los 16 módulos, con lo que se aprende en cada uno, están en la [ruta de aprendizaje del taller](../redes-linux/README.md#ruta-de-aprendizaje).

## Fase 3 · 🛡️ Seguridad de redes ✅

Segundo taller de la serie. Endurece la misma red de oficina de Redes Linux (fase 2) y añade la mirada del atacante y del analista. **Requisito:** Redes Linux. **Duración:** ~13 h.

**Estado:** disponible, en `seguridad-redes/`, del 00 al 15 (17-12-2026). Prueba completa en verde.

**El laboratorio:** el de Redes Linux (mismos equipos y redes `rl-*`, y sus scripts), con la imagen `localhost/rl-sec:1` (`FROM rl-net:1`, ~400 MB) y un equipo `atacante` (`198.51.100.66`) en la internet simulada. `scripts/escenario.sh oficina` monta la oficina del final del 10 de Redes Linux más el atacante.

**Ética:** todo ataque o escaneo se hace **solo** contra el laboratorio propio. El módulo 00 lo deja por escrito.

| # | Módulo | Herramientas (licencia) |
|---|---|---|
| 00 ✅ | Conceptos: tríada CIA, superficie de ataque, defensa en profundidad, MITRE ATT&CK, ética y ley | — |
| 01 ✅ | Reconocimiento: qué ve un atacante | nmap (licencia propia, libre con condiciones) |
| 02 ✅ | Firewall de host: stateful, política *drop*, logs | nftables (GPL-2.0) |
| 03 ✅ | Firewall perimetral por zonas: LAN, DMZ, WAN. Es el modelo mental de FortiGate (interfaces, zonas, políticas) | nftables |
| 04 ✅ | Publicar servicios con DNAT a la DMZ | nftables |
| 05 ✅ | conntrack, límites de tasa y logs del firewall | conntrack-tools (GPL-2.0) |
| 06 ✅ | SSH a fondo: claves, endurecimiento, túneles, ProxyJump/bastión | OpenSSH (BSD) |
| 07 ✅ | TLS y PKI: CA propia, certificados, mTLS | OpenSSL (Apache 2.0) |
| 08 ✅ | VPN entre sedes y acceso remoto | WireGuard (GPL-2.0) |
| 09 ✅ | IPsec, el puente hacia las VPN de FortiGate | strongSwan (GPL-2.0) |
| 10 ✅ | Proxy y reverse proxy | Squid (GPL-2.0), nginx (BSD) |
| 11 ✅ | IDS: reglas y alertas | Suricata (GPL-2.0) |
| 12 ✅ | Análisis de tráfico en pcaps: escaneo, fuerza bruta, túnel DNS, *beaconing* | tshark (GPL-2.0) |
| 13 ✅ | Fallos en la LAN: IP duplicada y DHCP no autorizado; inspección ARP y DHCP snooping en el switch (sin escribir ataques) | iputils arping, nmap, nftables `bridge` |
| 14 ✅ | Segmentación y zero trust: firewall este-oeste, sets de administradores y acceso al panel por certificado (mTLS) | nftables, nginx |
| 15 ✅ | Reto final: un administrador en la sede 2, sin guía y sin romper nada | Todo lo anterior |

**Exploración (diciembre de 2026, Ubuntu 26.04, kernel 7.0, Podman rootless):** funcionan dentro de los contenedores, con `NET_ADMIN` y `NET_RAW`: `nmap`, `nftables` con `log group` (NFLOG, que se lee con `tcpdump -i nflog:N`; el `log` normal no se ve desde otro espacio de red), `conntrack`, WireGuard (`ip link add … type wireguard`), IPsec (`ip xfrm` y el `charon` de strongSwan), Suricata 7 (con las reglas ET Open del paquete), Squid, nginx y OpenSSH. Scapy no está en Alpine 3.22 y se instala con `pip`. **Zeek no está en Alpine**: para el 12 basta `tshark`, o se usa una imagen aparte. En Ubuntu, AppArmor no deja mandar señales a `tcpdump` dentro del contenedor (`pkill` no lo para): las guías usan `tcpdump -c N`.

## Fase 4 · 🔥 FortiGate + FortiAnalyzer (solo documentado)

**Por qué:** son un firewall y un analizador de logs muy extendidos en empresas. El objetivo es llegar con las bases de los dos talleres de redes y traducirlas a FortiOS: interfaces, zonas, objetos, políticas, NAT, VPN y logs.

**Requisito:** Redes Linux y Seguridad de redes. **Taller no afiliado a Fortinet.**

> ⚠️ **Cautela:** todo el taller se hace en un laboratorio propio y aislado (VMs en una red de libvirt sin salida a internet salvo para activar las licencias). Nunca se conecta a equipos reales (firewalls, analizadores de logs, consolas en la nube) de ninguna organización, ni se usan sus configuraciones, logs, certificados o credenciales.

**Laboratorio:** KVM/libvirt (virt-manager) con:
- un FortiGate-VM en lugar del router Linux de la oficina;
- un FortiAnalyzer-VM;
- los equipos de la oficina como contenedores o VMs Linux.

Las imágenes se descargan del portal de soporte de Fortinet con una cuenta.

**Licencias trial permanentes:** no caducan, pero exigen una cuenta de FortiCloud y conexión a internet para activarse.

| Producto | Límites |
|---|---|
| FortiGate-VM | 1 vCPU y 2 GB de RAM; 3 interfaces, 3 políticas y 3 rutas; solo cifrado bajo; sin FortiGuard ni soporte |
| FortiAnalyzer-VM | 3 dispositivos/VDOMs, 2 ADOMs, 1 GB/día de logs; sin servicios ni soporte |

**Consecuencias para el diseño:**
- Los módulos son pequeños y se restaura una configuración base entre uno y otro.
- Los perfiles de seguridad (AV, IPS, filtrado web) se verán sin firmas actualizadas.
- La VPN IPsec queda limitada por el cifrado bajo.
- `check.sh` consulta la API REST de FortiOS con un token de **solo lectura creado en el laboratorio**.

**Temario borrador:**
1. GUI y CLI.
2. Interfaces y zonas.
3. Objetos.
4. Políticas.
5. NAT (SNAT y VIP).
6. Rutas estáticas.
7. Endurecer la administración (trusted hosts, perfiles de administrador).
8. Envío de logs a FortiAnalyzer.
9. Log View, FortiView, reportes y *event handlers*.
10. Diagnóstico: `diagnose sniffer packet`, `diagnose debug flow`.
11. Copias y revisiones de configuración.
12. IPsec.
13. Reto final.

**Complemento:** los cursos gratuitos de [Fortinet Training Institute](https://www.fortinet.com/training/cybersecurity-professionals.html) (FortiGate Operator) para la teoría; los laboratorios oficiales son de pago.

Fuentes:
- [Trial permanente de FortiGate-VM](https://docs.fortinet.com/document/fortigate/7.6.4/administration-guide/441460/permanent-trial-mode-for-fortigate-vm)
- [Licencia trial de FortiAnalyzer-VM](https://docs.fortinet.com/document/fortianalyzer/8.0.0/vm-trial-license-guide/131614/licensing)

## Fase 5 · 📈 Observabilidad de contenedores

**Requisito:** el taller de Podman (sobre todo 07, 08, 09 y 11). **Duración:** 4–5 h.

**Hilo conductor:** `lab-app` + Redis, instrumentados, con un stack de observabilidad que corre en un pod. El reto final es **diagnosticar un incidente** inyectado (latencia, caída de Redis, fuga de memoria) usando solo los paneles, los logs y las trazas.

| # | Módulo | Herramientas (licencia) | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos: métricas, logs y trazas; métodos RED y USE; cardinalidad | — | — |
| 01 | Lo que Podman ya te da: `stats`, `events`, healthchecks, logs a journald | Podman, journald | Healthcheck y driver de logs configurados |
| 02 | Métricas de contenedores (sin root) | prometheus-podman-exporter (Apache 2.0), Prometheus (Apache 2.0) | `up == 1` en la API de Prometheus |
| 03 | Instrumentar la app: `/metrics` con contadores, histogramas y etiquetas | prometheus_client (Apache 2.0) | La métrica de la app aparece en Prometheus |
| 04 | Paneles como código (*provisioning*), no a mano | Grafana OSS (AGPL-3.0) | El panel existe vía la API de Grafana |
| 05 | Logs centralizados: de journald a Loki, consultas LogQL | Loki (AGPL-3.0), Grafana Alloy (Apache 2.0) | Una consulta LogQL devuelve líneas de `lab-app` |
| 06 | Alertas: contenedor caído, *unhealthy*, latencia alta | Prometheus + Alertmanager (Apache 2.0) | La alerta se dispara al parar Redis |
| 07 | Trazas: de la petición HTTP a Redis | OpenTelemetry (Apache 2.0), Jaeger (Apache 2.0) | Existe una traza con los dos servicios |
| 08 | Todo el stack como Quadlet / Kube YAML | Podman | Servicios activos tras `daemon-reload` |
| 09 | Reto final: encontrar la causa del incidente | Todo lo anterior | Respuesta correcta + alerta resuelta |

Grafana y Loki son AGPL-3.0: libres, pero copyleft de red. Para un taller interno no cambia nada; se indica igualmente.

## Fase 6 · 🐚 Bash y systemd

Un solo taller que une lo que antes eran dos ideas separadas ("Shell esencial" y "systemd para desarrolladores"). El 00b de Podman se queda como está: es lo mínimo para ese taller; este va más a fondo.

**Duración:** 4 h en 2 sesiones. **Sin `sudo`:** todo con unidades de usuario (`systemctl --user`).

**Hilo conductor:** un script `lab-vigia` que comprueba si unas URLs responden y guarda un registro. Primero se escribe bien en Bash; después se convierte en servicio, se programa con un timer, se consultan sus logs y se aísla.

| # | Módulo | Herramientas | Qué verifica `check.sh` |
|---|---|---|---|
| **Bash** | | | |
| 01 | Scripts que no fallan en silencio: `set -euo pipefail`, comillas, códigos de salida | Bash, ShellCheck (GPL-3.0) | ShellCheck limpio |
| 02 | Argumentos y ayuda: `getopts`, `--help`, valores por defecto | Bash | `lab-vigia --help` y los errores de uso |
| 03 | Funciones, `trap` y limpieza; logs con fecha a stderr | Bash | Limpia archivos temporales al fallar |
| 04 | Procesar texto: `grep`, `sed`, `awk`, `jq` | coreutils, jq (MIT) | Resumen correcto a partir de un log dado |
| 05 | Tests de scripts | bats-core (MIT) | Los tests pasan |
| **systemd** | | | |
| 06 | Unidades: servicio `oneshot` y `simple`, `systemctl --user`, estados | systemd | El servicio corre y termina bien |
| 07 | Timers, el cron moderno: `OnCalendar`, `Persistent=`, `systemctl list-timers` | systemd | El timer está activo y se ha disparado |
| 08 | El journal: `journalctl -u`, prioridades, `--since`, salida JSON, `systemd-cat` | journald | Hay entradas del servicio con la prioridad correcta |
| 09 | Configuración y dependencias: `EnvironmentFile=`, `Restart=`, `After=`/`Requires=`, unidades *path* | systemd | Reacciona al cambiar un archivo vigilado |
| 10 | Aislar un servicio: `ProtectSystem=`, `PrivateTmp=`, `NoNewPrivileges=`, `systemd-analyze security` | systemd | La puntuación de exposición baja de un umbral |
| 11 | Reto final: `lab-vigia` como servicio programado, aislado, con logs y tests | Todo lo anterior | Todo lo anterior |

El módulo 10 enlaza con el taller de seguridad (mismas ideas aplicadas a servicios, no solo a contenedores) y el 08 con el de observabilidad (journald es la fuente de logs).

## Fase 7 · ☁️ AWS en local con AWS Emulator

**¿Es realista?** Sí, con matices.

**A favor:**
- AWS publicó el **AWS Emulator** el 11 de noviembre de 2026. Es su emulador oficial, de código abierto (CC0 1.0, con código de terceros bajo Apache 2.0).
- Ejecuta en tu máquina las llamadas de la AWS CLI y de los SDK, sin cuenta y sin coste.
- Funciona offline una vez instalado.
- En Linux hay paquete nativo (RPM/DEB). Para contenedores, AWS da un Dockerfile oficial, pero no publica imagen: **construirla con Podman ya es un ejercicio** que enlaza con el 06.

**Los matices:**
- **Tiene un mes de vida.** Una prueba no oficial de la versión 1.0.569 dio ~78 % de las pruebas en verde; donde mejor funciona es en S3, DynamoDB y SQS.
- **El estado vive en memoria:** se pierde al parar el emulador.
- **No sirve para probar la seguridad de la aplicación** (lo dice su propia documentación).
- **Rootless:** hay notas de la comunidad sobre `--userns=keep-id` y sobre TLS cuando el cliente está en otro contenedor.
- **LocalStack ya no es alternativa libre:** desde el 23 de marzo de 2026 su imagen exige cuenta y token.
- **Plan B libre:** el modo servidor de moto (Apache 2.0), más limitado.

**Propuesta:**
1. **Exploración de 1–2 días**, en cuanto haya tiempo:
   - instalarlo en una VM;
   - construir su imagen con Podman y correrla rootless;
   - fijar una versión;
   - probar S3, DynamoDB, SQS y Lambda con la CLI y con Python (boto3);
   - anotar qué falla.
2. **Si la exploración sale bien**, escribir el taller hacia el segundo trimestre de 2027, con la versión fijada. Borrador de hilo conductor:
   - `lab-app` guarda las visitas en **DynamoDB** en lugar de Redis;
   - sube archivos a **S3**;
   - encola trabajos en **SQS**, que procesa una **Lambda**.

   Cada `check.sh` consulta el emulador con la AWS CLI.
3. **Requisitos:** taller de Podman y nociones básicas de AWS (o un módulo 00 de conceptos).

Fuentes:
- [SiliconANGLE: anuncio de AWS Emulator](https://siliconangle.com/2026/11/11/amazons-open-source-aws-emulator-lets-developers-validate-their-code-locally-without-the-cloud/)
- [AWS Builder: AWS Emulator en la práctica](https://builder.aws.com/content/3M3qSo4KH3KNMJdJ6SExYVuylnA/aws-emulator-in-practice-test-aws-on-your-machine-with-no-account-and-no-cost)
- [Primeras pruebas y cobertura](https://cloudsecurityinpractice.com/en/2026/11/16/aws-emulator-first-hands-on-tests/)
- [Imagen comunitaria para Docker/Podman](https://github.com/xSAVIKx/aws-emulator-docker)
- [Cambio de licencia de LocalStack](https://github.com/awspring/spring-cloud-aws/issues/1586)

### Plan actualizado (17-12-2026)

De la investigación de la fase 10 ([informe 04](plan-agentes/investigacion/04-nube-y-costos.md)). Sustituye a la propuesta de arriba cuando se haga la exploración. Versión de entonces: v1.0.1299 (17-12-2026), 77,6 % de las pruebas de fidelidad en verde; telemetría activada por defecto.


**Cambios respecto al borrador del ROADMAP:**
- La versión ya no es la 1.0.569. Se fija una concreta con la URL versionada, porque salen varias al día.
- El ~78 % se mantiene: hoy es 77,6 % global.
- Se evita CloudFormation (35 %). Para IaC, OpenTofu contra el endpoint, si la exploración lo confirma.
- Se añade un módulo de costes, que conecta con el curso de agentes.

**Requisitos offline (todo se baja en el 01):**
- RPM fijado;
- imagen construida con Podman;
- ruedas de `boto3`/`awscli`;
- foto de precios: los JSON de la Price List recortados a us-east-1 y a los servicios del taller.

Telemetría siempre apagada.

| Nº | Módulo | Qué se hace | `check.sh` comprueba |
|---|---|---|---|
| 00 | Conceptos | API de AWS, SigV4, regiones, qué emula y qué no (IAM), modelo de costes | Cuestionario corto |
| 01 | Instalar y fijar | Dockerfile oficial adaptado a Podman (`ADD` de la versión fijada, `--userns=keep-id`, `-p 127.0.0.1:9297:9297`, `--memory=2g`), telemetría apagada; bajar la foto de precios | `aws-emulator -v` da la versión fijada; `/__admin/health` responde `ok`; el log dice telemetría *off* |
| 02 | Apuntar CLI y boto3 | Variables de entorno, `ca.pem`, `unset` de credenciales reales | `aws sts get-caller-identity` devuelve `000000000000` y la clave empieza por `EMULATOR` |
| 03 | S3 | Buckets, objetos, versionado, URL prefirmada | El objeto existe, con dos versiones; la URL prefirmada descarga con `curl` |
| 04 | DynamoDB | `lab-app` guarda visitas en DynamoDB; consulta y GSI | Tabla `ACTIVE`; el contador sube tras 3 peticiones |
| 05 | SQS y SNS | Cola con DLQ y *fan-out* SNS→SQS | Un mensaje envenenado acaba en la DLQ |
| 06 | Lambda | Función ZIP en Python consumiendo SQS | La cola queda vacía y el resultado está en S3 (depende de la exploración) |
| 07 | Lo que el emulador no prueba | Política IAM que deniega; en local pasa igual | El script demuestra que la llamada pasa y lo marca como «verificar en AWS» |
| 08 | Costes de la arquitectura | `costes.py` lee la foto de precios y un `uso.yaml` y calcula el €/mes de la arquitectura de los módulos 03–06; después, la alternativa EC2/VPS | Total dentro de un rango; el informe nombra NAT, IPv4, egress y logs |
| 09 | Pruebas y agente | `pytest` contra el emulador, espera a `/__admin/health`, `--idle-timeout`; un agente itera en local | Las pruebas pasan sin red (`--network=none` para el cliente, si se puede) |
| 10 | Reto | Pipeline completo + informe de costes + ADR | Todo lo anterior |

**Exploración previa (1–2 días, en VM):**
- Lambda con Python.
- SNS→SQS.
- OpenTofu con `endpoints`.
- El fallo de reinicio de Podman (#631).
- Arrancar sin red tras la instalación.

---

## Fase 8 · 🔀 n8n: automatización de procesos

De lo académico a lo práctico: empieza con qué es un flujo, un *item* y una expresión, y termina con un servicio que se puede ofrecer a una empresa o una dependencia de gobierno (diagnóstico, implantación, operación). **Requisito:** Podman 01–10 (contenedores, volúmenes, redes, Compose). **Duración:** ~10–12 h en 4 sesiones.

**Estado:** en construcción, en `n8n/`. Hechos: del 00 al 10.

**El laboratorio:** todo en contenedores rootless con prefijo `n8n-lab-`, sin cuentas externas:

```text
 [n8n-lab-n8n] ──── [n8n-lab-db]      Postgres: datos de n8n y la base del cliente
       │  ├──────── [n8n-lab-mail]    Mailpit: SMTP/IMAP falso con bandeja web
       │  └──────── [n8n-lab-api]     API simulada de la organización (trámites, ciudadanos, áreas, plazos)
       └ bloque 4:  [n8n-lab-redis] + [n8n-lab-worker]   (modo cola) y proxy inverso con TLS
```

**Hilo conductor:** una dependencia de gobierno ficticia (datos sintéticos) que automatiza sus procesos de módulo a módulo: recepción de solicitudes, oficios, turnado entre áreas y plazos. Lo aprendido se traslada a cualquier empresa; el 15 lo hace explícito. Los workflows viven en el repo como JSON (`n8n import:workflow`), así que cada solución se importa y cada `check.sh` los prueba de verdad: llama al webhook con `curl`, mira la bandeja de Mailpit o consulta Postgres.

| Bloque | # | Módulo | Qué verifica `check.sh` |
|---|---|---|---|
| **1 · Fundamentos** | 00 ✅ | Conceptos: automatización, disparadores, nodos, *items*, JSON; n8n frente a Zapier, Make y Node-RED; la licencia | — |
| | 01 ✅ | El laboratorio: n8n con Podman, volumen, cuenta de propietario, primer workflow manual, exportarlo como JSON | Contenedor sano (`/healthz`), workflow importado |
| | 02 ✅ | Datos e *items*: expresiones `{{ }}`, Edit Fields, IF, Switch, Merge | El workflow produce la salida esperada |
| | 03 ✅ | Webhooks y HTTP: Webhook, Respond to Webhook, HTTP Request contra la API simulada | `curl` al webhook devuelve lo pedido |
| **2 · Construir bien** | 04 ✅ | Programar y repetir: Schedule, Loop Over Items, paginación, Wait | Filas procesadas sin duplicar |
| | 05 ✅ | Nodo Code (JavaScript y Python) y cuándo **no** usarlo | Transformación correcta |
| | 06 ✅ | Credenciales y correo: SMTP/IMAP con Mailpit, cifrado de credenciales (`N8N_ENCRYPTION_KEY`) | El correo llega a Mailpit |
| | 07 | Bases de datos: Postgres con usuario de permisos mínimos, *upsert*, inyección SQL y parámetros | La tabla queda como se espera y la inyección no cambia nada |
| | 08 | Archivos: CSV de entrada con duplicados (Remove Duplicates), acuse CSV, reporte Excel, texto de un PDF | El archivo generado es válido |
| | 09 | Errores y robustez: Error Trigger, reintentos, salida de error por fila, `Idempotency-Key`; sub-workflows en un reto | Un fallo provocado avisa por correo y no duplica |
| **3 · Escenarios** | 10 | IA en flujos: clasificar correos y extraer datos de documentos con un modelo local (opcional) | Clasificación sobre un lote de prueba |
| | 11 | Trámite ciudadano: formulario, validación, expediente, notificación y seguimiento | Proceso completo con datos de prueba |
| | 12 | Oficialía de partes: recepción, folio, turnado, acuse y semáforo de plazos | Folios y acuses correctos |
| **4 · Producción y producto** | 13 | Desplegar en un VPS: Compose/Quadlet, proxy inverso con TLS, `WEBHOOK_URL`, modo cola con workers (en VM) | Webhook por HTTPS; un worker ejecuta |
| | 14 | Operar: respaldos y restauración, actualizaciones, métricas, workflows en git con la CLI, seguridad | Restauración probada |
| | 15 | Reto final: el paquete para un cliente: diagnóstico de procesos, workflows, runbook, respaldo y propuesta con costos | Entregables presentes y workflows que pasan |

**La licencia importa para el producto.** n8n no es FOSS: usa la *Sustainable Use License* (fair-code) y las partes `.ee` necesitan licencia comercial. Según su FAQ (diciembre de 2026): uso interno en una empresa, sí; consultoría y construir workflows para clientes, sí, si el cliente no entra en tu instancia; instalar y mantener n8n **en el servidor del cliente**, sí; ofrecer n8n alojado para que los clientes construyan sus flujos (SaaS), no; cobrar hosting de una instancia en tu VPS, zona gris (preguntar a n8n). La edición Community no trae SSO, git integrado, secretos externos ni *log streaming*; el modo cola sí. El módulo 00 lo explica y el 15 diseña la oferta dentro de esos límites: consultoría e instalación en el servidor del cliente.

**Decisiones (diciembre de 2026):** dependencia de gobierno en todo el taller; IA con Ollama local y opcional; la oferta del reto final es consultoría e instalación en el servidor del cliente (sin hosting propio). 

**Exploración (diciembre de 2026, Podman 5.8 rootless):** `docker.io/n8nio/n8n:3.5.6` (1,45 GB; base Alpine endurecida, sin `python3`). Arranca en ~6 s y `/healthz` responde `{"status":"ok"}`. Todo lo que necesita el probador funciona sin interfaz: la cuenta de propietario con `POST /rest/owner/setup`, `n8n import:workflow` y `n8n execute --id … --rawOutput` dentro del contenedor (con `N8N_RUNNERS_BROKER_PORT` distinto, porque el n8n que corre ya ocupa el 5679). El nodo Code en Python necesita la imagen `n8nio/runners:3.5.6` (corredores externos): se decide al escribir el 05. Sin red (`--network none`) arranca igual. `/healthz` responde antes de que n8n esté listo: hay que esperar a `/healthz/readiness`.

## Fase 9 · 🦀 Rust: una serie de tres talleres

**Por qué una serie y no un taller.** Hay tres públicos y tres preguntas distintas: *¿cómo se escribe Rust?*, *¿cómo meto Rust en lo que ya tengo?* y *¿cómo me ayuda la IA a migrar, y cómo uso IA desde Rust?*. Un solo taller que lo cubra todo duraría 30 h y nadie lo terminaría. Los tres comparten el mismo **hilo conductor**: `logstats`, un script de Python que resume un log de accesos (`rust/referencia/`). El núcleo que se escribe en el primero se reutiliza en los otros dos.

**Público:** personas que ya programan en TypeScript o Python. Cada concepto se presenta comparándolo con su equivalente (aviso `🔁` en las guías).

**Criterios del ROADMAP:** todo corre en una laptop, sin cuentas; tras instalar Rust (y descargar las dependencias una vez con `cargo fetch`), funciona offline. Licencias: Rust, Cargo y las crates elegidas son MIT/Apache-2.0.

### 9a · Fundamentos de Rust (`rust/`, disponible)

**Duración:** ~10–12 h en 3–4 sesiones. **Hechos:** 00 al 12 (disponible desde el 16-12-2026). El temario completo está en la [ruta del taller](../rust/README.md#ruta-de-aprendizaje): instalación, Cargo, tipos, funciones, *ownership*, structs y enums, errores, colecciones, traits, módulos y pruebas, y la migración de `logstats` con una **prueba diferencial** (misma entrada en Python y en Rust, misma salida) y una medición con un millón de líneas.

**Decisiones:** los proyectos del alumno van en `rust/lab/` (ignorado por Git); desde el 03, los retos son *katas* con `cargo test` (los tests son la especificación); el probador copia de `solution/pasoN.rs` lo que el alumno escribe en el editor.

### 9b · Rust en producción: el mismo núcleo en cuatro sitios

**Requisito:** 9a, y Podman 01–06 para el módulo del contenedor. **Duración:** ~8–10 h.

| # | Módulo | Herramientas (licencia) | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Cómo se oxida software: reescritura total frente a incremental (*strangler fig*), dónde poner la frontera. Casos: Firefox (*Oxidation*, Stylo), Android (solo lo nuevo en Rust), fish 4.0 (port por partes desde C++) y Git (Rust opcional → obligatorio). El «por qué ahora» ya está en el 00 de 9a | — | — |
| 01 | Workspace de Cargo: el núcleo como biblioteca y varios binarios encima | Cargo | `cargo test --workspace` pasa |
| 02 | Lifetimes y *smart pointers* lo justo para APIs (`Box`, `Rc`, `Arc`) | — | katas con `cargo test` |
| 03 | Concurrencia: procesar el log en paralelo | Rayon (MIT/Apache-2.0) | mismo resultado, menos tiempo |
| 04 | `async` y una API HTTP | Tokio, Axum (MIT) | `curl` a la API devuelve el resumen |
| 05 | La API en un contenedor `FROM scratch` con un binario estático (musl) | Podman | la imagen pesa < 20 MB y responde |
| 06 | Rust desde Python: el núcleo como módulo nativo | PyO3, maturin (MIT/Apache-2.0) | `import logstats_rs` desde Python da lo mismo que el script |
| 07 | Rust desde Node/TS | napi-rs (MIT) | lo mismo desde Node |
| 08 | Rust en el navegador: el núcleo en WebAssembly | `wasm-bindgen`, `wasm-pack` (MIT/Apache-2.0) | una página analiza un log **sin subirlo** a ningún servidor |
| 09 | Reto final: una mini caja de herramientas web que procesa archivos en el navegador | todo lo anterior | las herramientas funcionan offline |

**Inspiración del 08–09:** sitios como [JellyKit](https://jellykit.net/es/about/), que ofrecen cientos de herramientas (PDF, imágenes, cifrado) que se ejecutan en el navegador sin subir los archivos. JellyKit está hecho con librerías de JavaScript; el reto es **reimplementar la idea** (no su código) con Rust y WebAssembly: por ejemplo, un calculador de hashes, un conversor de imágenes y el analizador de logs. Es el ejemplo perfecto de por qué se elige Rust: rápido, seguro y portable al navegador.

### 9c · Rust e IA

**Requisito:** 9a (9b recomendado). **Duración:** ~6–8 h. **Pendiente de decidir:** qué herramienta pequeña de código abierto se reimplementa en el módulo 03 (candidatas: un subconjunto de `wc`/`cut`, un formateador de JSON, un conversor CSV↔JSON; que tenga una licencia permisiva y una batería de pruebas que sirva de oráculo).

| # | Módulo | Qué se aprende |
|---|---|---|
| 00 | Migrar con IA sin perder el control | por qué el compilador y las pruebas son el mejor revisor del código generado; riesgos (código que «parece» Rust idiomático y no lo es, `unwrap` y `clone` por todas partes) |
| 01 | Pruebas de caracterización primero | capturar el comportamiento actual (*golden files*) **antes** de pedirle nada a la IA |
| 02 | Migrar un módulo de Python con un asistente | el ciclo: pedir, compilar, leer el error, pasar Clippy, prueba diferencial |
| 03 | Reimplementar una herramienta usando la original como oráculo | *differential testing* y *property testing* (`proptest`), como hace `uutils` con las pruebas de GNU; sala limpia y licencias |
| 04 | Llamar a un modelo de lenguaje desde Rust | un cliente HTTP (`reqwest`, `serde`) contra una API de LLM; *streaming* |
| 05 | Un modelo local | Ollama o `candle` (Apache-2.0/MIT), offline tras descargar el modelo (como el 10 de n8n) |
| 06 | Reto final | una CLI que resume el log y pide a un modelo una explicación de las anomalías |

**Sobre ingeniería inversa.** Solo se reimplementa código propio o comportamiento público y documentado, respetando licencias; nunca se descompila software ajeno. Se explica en el 00 de 9a («Reescribir, reimplementar e ingeniería inversa»).

## Fase 10 · 🤖 Ingeniería con agentes: una serie de tres talleres

> Investigación de partida en [`docs/plan-agentes/investigacion/`](plan-agentes/investigacion/): fuentes y prácticas (01), harness y herramientas (02), lenguajes, Rust y Bun (03), nube y costos (04), diagramas y documentación (05). Encargo y decisiones en el vault (`notas/ingenieria-agentes.md`).

**La tesis.** Cada vez escriben más código los agentes. La persona escribe menos código y decide más: arquitectura, dependencias, qué se verifica y cómo, seguridad de memoria, rendimiento, costo, despliegue, y cómo se explica a otras personas. Al terminar la serie, un developer usa agentes para hacer software robusto, con buena arquitectura, que se puede llevar a la nube sin costos innecesarios, y **revisa pruebas y evidencias, no cada línea de código**.

**Por qué una serie.** Son tres preguntas distintas: *¿cómo trabajo con un agente sin perder el control?*, *¿qué decido yo y cómo lo hago cumplir?* y *¿cómo lo explico a mis colegas?*. Juntas serían ~25 h. Cada taller dura una semana a ritmo de trabajo (~8 h) y se puede hacer por separado.

**Criterios del ROADMAP, con dos excepciones.** Se verifica con scripts y corre en una laptop, pero **no es offline**: el harness principal usa un modelo en la nube. Lo que se pueda hacer con un modelo local (Ollama) se marca. Y el harness principal (Claude Code) es propietario: todo lo portable (`AGENTS.md`, skills, MCP, worktrees, CI) se enseña para que funcione también con OpenCode (MIT) o Codex CLI (Apache-2.0); lo propio de Claude Code (hooks, permisos, plugins) va marcado.

**Hilo conductor:** una app nueva y vistosa que crece en los tres talleres (ver candidatas abajo).

### 10a · El oficio con agentes (`ingenieria-agentes/`)

**Duración:** ~8–10 h. **Requisito:** saber programar y usar git.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos | *Vibe coding* frente a ingeniería con agentes; el agente como generalista (por qué varios agentes «especializados» suelen costar más y salir peor, y cuándo sí conviene un subagente: contexto aislado, búsqueda en paralelo); revisar pruebas, no código; dónde está la información de autoridad | — |
| 01 | El repo amigable | `AGENTS.md`/`CLAUDE.md` cortos, con los comandos exactos de prueba, lint y tipos | existe, < 100 líneas y cada comando citado sale con 0 |
| 02 | Pruebas primero | Caracterizar el comportamiento antes de pedir cambios; el agente no toca las pruebas | las pruebas pasan y `git diff --stat tests/` sale vacío |
| 03 | Una skill propia | `SKILL.md` portable (estándar abierto) con su script | frontmatter válido y la skill produce el archivo esperado |
| 04 | Hooks y permisos | Un hook que bloquea con *exit 2*; reglas *deny* para `.env` | el hook devuelve 0/2 con un JSON de ejemplo; la lectura de `.env` falla |
| 05 | MCP | Un servidor MCP mínimo que solo acepta rutas del repo; inyección de prompts y la «tríada letal» | `inspector --cli` lista la herramienta; una ruta fuera del repo da error |
| 06 | En paralelo | Varias tareas en git worktrees; `herdr` (Apache-2.0) para ver varios agentes a la vez | dos worktrees, cada rama en verde, merge sin conflictos |
| 07 | CI y modo headless | CI como red de seguridad; `claude -p --output-format json` en un pipeline | el workflow bloquea un cambio roto preparado; el JSON es válido |
| 08 | Costo por tarea resuelta | La misma tarea con dos modelos (o dos harnesses): tokens, costo y si pasa | tabla generada por script |
| 09 | Reto | Una función nueva de punta a punta: plan, pruebas, implementación por el agente, CI en verde, sin tocar pruebas | todo lo anterior |

### 10b · Decidir y hacer cumplir: arquitectura, lenguaje y costo

**Duración:** ~8–10 h. **Requisito:** 10a; Podman 01–06. Remite a Rust 9a/9b/9c sin enseñar Rust.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos | El costo y la latencia son requisitos que se escriben antes; los números de la seguridad de memoria (Android, MSRC, CISA); la ola de reescrituras y sus fallos (Bun Zig→Rust con agentes; uutils en Ubuntu) | — |
| 01 | Decisiones por escrito | ADR por decisión; C4 de contexto y contenedores | ADR con estado, contexto y consecuencias |
| 02 | Límites que se cumplen | Monolito modular; un linter de imports impide cruzar límites | el linter pasa tras la función que añade el agente |
| 03 | Dependencias | Auditoría, licencias y SBOM antes de aceptar lo que trae el agente (enlaza con la fase 1) | ninguna dependencia nueva sin licencia permitida ni CVE con arreglo |
| 04 | Medir la cola | El mismo servicio en Go y en Rust: p50, p99, p99.9; `GOGC`/`GOMEMLIMIT` (caso Discord) | el script extrae los p99 y el informe explica la diferencia |
| 05 | El compilador como barrera | Un agente porta un módulo con `forbid(unsafe_code)` y Clippy estricto; y un fallo de lógica que compila y solo la prueba detecta | compila, Clippy limpio, prueba diferencial en verde, `unwrap()` bajo un umbral |
| 06 | Elegir runtime de JS/TS | Node frente a Bun: arranque, `bun build --compile`, incompatibilidades | tabla de tiempos y decisión razonada |
| 07 | Eficiencia es dinero | CPU y RAM por petición pasadas a $/mes | el informe cuadra con la medida |
| 08 | Estimar antes de desplegar | Precios públicos de AWS guardados + `costes.py`; NAT, IPv4, egress y logs | el total coincide (±1 %) y nombra las cuatro trampas |
| 09 | Reto | El agente propone dos arquitecturas, las estima, elige con un ADR y la despliega en local (AWS Emulator o Podman) | todo lo anterior |

### 10c · Explicar y colaborar

**Duración:** ~6 h. **Requisito:** 10a. Markdown para lo que lee y compara el agente (diffs, reglas, ADR); HTML de un solo archivo para lo que leen personas; la fuente siempre en el repo.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos | ¿Hace falta un diagrama?; C4, secuencia y estados (lo que de verdad se usa); el flujo de 8 pasos con el agente | — |
| 01 | Diagrama como código | Mermaid con `accTitle`/`accDescr`, flechas con verbo, ≤ 9 cajas | compila, tiene texto alternativo y no tiene flechas «usa» |
| 02 | Exactitud antes que estilo | Cada caja y flecha contra el código o salidas reales | tabla afirmación/evidencia sin huecos |
| 03 | Una página HTML que pasa revisión | Un solo archivo, claro y oscuro, `<figure>` con descripción | sin recursos externos, contraste (axe-core) en los dos temas, enlaces, 360 px |
| 04 | Paso a paso que no se rompe | Animación guiada con datos reales | texto dentro de su caja y cada valor en las salidas reales |
| 05 | Maquetas para decidir | 3–4 propuestas en un HTML, escenarios difíciles y un prompt exportado para el agente | la maqueta trae escenarios vacío/muchos/error y exporta el prompt |
| 06 | Reto | Explicar la arquitectura de 10b a otro equipo: C4, un paso a paso y un ADR legible | todo lo anterior |

### Relación con otros talleres

- **Rust 9c (Rust e IA):** se solapa en parte con 10a-02 y 10b-05, y no pasa nada: cada serie es independiente.
- **AWS en local (fase 7):** es el destino de despliegue de 10b-09; su plan está actualizado con la investigación de diciembre de 2026.
- **Seguridad de contenedores (fase 1):** 10b-03 reutiliza Trivy y el SBOM.

### Decisiones del usuario (17-12-2026)

1. **Nombre:** «Ingeniería con agentes».
2. **Hilo conductor:** una **app nueva y vistosa**, no `logstats`. Candidatas abajo.
3. **Harness estándar:** Claude Code. Los ejercicios que se puedan hacer con un modelo local (Ollama) se marcan como tales.
4. **Rust 9c y esta serie se pueden solapar:** son cosas distintas. Esta serie se centra en la IA; Rust entra por las mismas razones por las que muchos equipos migran a Rust.

### Candidatas a hilo conductor

Tiene que servir a los tres talleres: pruebas y agentes (10a), arquitectura, lenguaje y costo (10b) y explicarla con diagramas (10c).

| App | Por qué es vistosa | Qué hace visible en 10b |
|---|---|---|
| **Un juego multijugador pequeño en el navegador** (original, partidas de 2–8 personas) | Se juega en clase; cada cambio se ve | Un servidor con *tick* fijo: una pausa del recolector de basura se nota como un tirón en pantalla, no solo como un número p99. WebSockets, costo de salida de datos y estado en memoria |
| **Un mapa en vivo de una ciudad sintética** (repartos, sensores) | Animación continua, muchos puntos moviéndose | Muchos eventos por segundo, colas, costo por evento, la cola de latencias |
| **Un estudio de imágenes en el navegador** (filtros con WebAssembly) | Resultado visual inmediato | Rust en el navegador (como ArtCraft), sin servidor: el costo más bajo es no tener backend |

---

## Fase 11 · 🧩 HTML efectivo con agentes

**Estado:** en construcción, en `html-agentes/`. Hecho: el catálogo (`html-agentes/catalogo/index.html`), con 31 fichas probadas con un agente y 29 ejemplos propios. **Requisito:** ninguno. **Duración:** ~6 h en 3 sesiones.

**Idea:** un plan, una revisión o una explicación se leen mejor como **un solo archivo HTML** (sin build ni red) que como un muro de markdown: cabe lo espacial (diffs, grafos), la comparación lado a lado, lo que hay que sentir (animación, arrastre) y lo que hay que decidir y devolver (editores con «Copiar como markdown»). Parte de [«The unreasonable effectiveness of HTML»](https://thariqs.github.io/html-effectiveness/) (Apache 2.0): patrones adaptados y traducidos; miniaturas, textos y prompts propios.

**Dos entregables:**

1. **Catálogo-chuleta:** una tarjeta por tipo de pedido con una miniatura SVG, para qué sirve, cuándo **no** usarlo, sus piezas y el prompt con variables `[así]` y botón «Copiar». Filtros por familia y búsqueda. Cada prompt se prueba con un agente antes de quitarle la marca «borrador».
2. **El taller**, un módulo por familia del catálogo:

| # | Módulo | Qué verifica `check.sh` |
|---|---|---|
| 00 | Por qué HTML, y cuándo quedarse en markdown | — |
| 01 | Explorar opciones: enfoques lado a lado, direcciones visuales, plan de implementación | Un solo archivo, sin red; columnas comparables |
| 02 | Revisar: PR anotado y explicación del PR para quien revisa | Cada nota tiene severidad y línea |
| 03 | Entender código: mapa de un módulo y recorrido de la pila | Las rutas citadas existen en el repo |
| 04 | Diagramas e ilustraciones: flujo con panel de detalle, figuras SVG descargables | Ningún texto se sale de su caja; cada SVG funciona suelto |
| 05 | Prototipos y animación: easing intercambiable, interacción sin librerías | `prefers-reduced-motion` respetado |
| 06 | Investigar y explicar: TL;DR, plegables, pestañas, simulación, glosario | — |
| 07 | Reportes, planes y presentaciones | — |
| 08 | Editores desechables: triage, configuración, prompts | El botón de exportar produce markdown/JSON válido |
| 09 | Descubrir lo que no sabes: puntos ciegos, entrevista, examen antes de fusionar | — |
| 10 | Sistema de diseño propio y reto final | Contraste AA en claro y oscuro |

**Comunes a todos los `check.sh`:** un solo archivo que abre sin red (ningún `src`/`href` externo), contraste AA y modo oscuro.

**Mejoras para el resto del repo:** comparar `_shared/style.css` y `_shared/diagrams.py` con el catálogo (paneles de detalle al hacer clic, leyendas, easing, figuras descargables) y aplicarlo primero al 03 y 04 de Seguridad de contenedores.

## Fase 12 · 🏭 Fábrica de software con agentes

**Estado:** en construcción (22-12-2026): hechos del 00 al 07. Enfoque aprobado: el contrato es la estación y la cola es la línea; la fábrica tiene un taller de planos (con la persona) y una línea de producción (sin ella). Investigación en [`plan-fabrica/investigacion/01-fuentes.md`](plan-fabrica/investigacion/01-fuentes.md) y las cuatro formas de montarla en [`plan-fabrica/propuestas.html`](plan-fabrica/propuestas.html). **Requisito:** 10a (pruebas como contrato, hooks, CI headless) y 11 (pedir páginas). **Duración:** ~10 h en 4 sesiones. **Carpeta:** `fabrica/`.

**La tesis.** Cuando los agentes escriben y revisan casi todo el código, la persona no desaparece: **cambia de sitio**. Sale de en medio (escribir y leer cada línea) y se queda en los extremos: **antes** (decidir qué entra, la spec, las pruebas de aceptación, el diseño del programa) y **después** (leer la evidencia, aprobar lo de riesgo y responder por el resultado). La parte de en medio la llevan una sesión por tarea y checks que el agente no puede tocar. Más agentes con roles fijos no es más fábrica: cuesta más y no mejora la calidad (medido; ver la investigación).

**Diferencia con la 10a.** La 10a enseña las herramientas con una tarea cada vez (pruebas primero, hooks, CI, paralelo, costo). La 12 monta **el sistema**: un flujo completo, de la señal al merge, que corre con varias tareas a la vez, decide qué necesita una persona y se mide.

**Proyecto:** uno nuevo, **Bodega**: la biblioteca de herramientas de un barrio (préstamos de taladros, escaleras, sierras). Bun + TypeScript + `bun:sqlite`, sin dependencias. Tiene lo que hace falta para practicar: invariantes (una herramienta no se presta dos veces: pruebas de propiedades), una interfaz que se prueba de punta a punta, una ruta de **alto riesgo** (multas y bloqueos de socios) y un backlog de tickets.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | El nuevo oficio | Los cinco niveles, dónde está la persona, un día en el nivel 4, las dos posturas (a oscuras y luces encendidas) | — |
| 01 | La bodega y su entorno | `CLAUDE.md` mínimo (solo lo que no se ve en el código), `scripts/check.sh` desde un clon limpio, deny para lo que no se deshace, skill `verify` | `check.sh` sale con error si algo falla; las reglas deny están; `verify` funciona en un clon limpio |
| 02 | «Hecho» antes del código | Spec corta, pruebas de aceptación E2E y de propiedades escritas antes y protegidas (deny, CODEOWNERS) | El commit del contrato solo trae pruebas; fallan antes y pasan después; nadie más las tocó |
| 03 | Diseñar antes de delegar | Revisión de producto con maqueta HTML interactiva (propuestas, escenarios difíciles, preguntas de producto y «Copiar prompt»), diseño del programa (tipos, firmas, árbol de archivos) y cortes verticales, como páginas de la fase 11 | El plan pasa `revisar.py` con un corte vertical por hito |
| 04 | Una tarea sola hasta el verde | `claude -p` con hook `Stop` (tope de 3 intentos) y la evidencia en el PR | La rama pasa `check.sh`; el PR trae la salida del check |
| 05 | Revisor nuevo y riesgo | `REVIEW.md` corto, revisor con contexto nuevo y tope de rondas, niveles de riesgo según las rutas que toca el cambio (script determinista). **Comentarios y markdown como pasivo** (Lauren Tan): un comentario que repite el código envejece y el siguiente agente le cree; solo queda el porqué que el código no puede decir. Un script en el check rechaza archivos `.md` que nadie pidió (fuera de `specs/` y `docs/`) y avisa si un diff sube los comentarios | El clasificador marca multas como alto y la documentación como bajo; el revisor no pasa de 3 rondas; el check rechaza un `NOTAS.md` sembrado y un diff lleno de comentarios que repiten el código |
| 06 | Varias a la vez | Una sesión principal que propone hilos, ≤ 3 en paralelo y sin tocar los mismos archivos | 3 ramas sin archivos en común, cada una en verde |
| 07 | La cola y el tablero de planta | Triaje humano, issues con criterios, un dispatcher mínimo y determinista que lanza un worker por ticket, y el **tablero** (kanban): columnas por estado (por firmar, en la línea, andón, esperando tu firma, hecho); cada tarjeta es una **tarea**, no un rol, con su hilo, su rama, el costo, la ronda y el estado del check, en vivo a partir de git y de una tabla SQLite | El dispatcher elige bien en `--dry-run`; sus reglas tienen pruebas; el tablero muestra las tareas reales de la corrida |
| 08 | El bucle externo | Escenarios ocultos (holdout) que el agente no ve, y un reporte semanal en HTML: costo, rondas, reverts, minutos de persona | El holdout corre fuera del repo; el reporte sale de datos reales |
| 09 | Reto: medir dos fábricas | La misma tanda de tareas con el enfoque «una sesión por tarea» y con una cadena de roles fijos; comparar costo, minutos de persona y holdout superado | Las dos corridas tienen sus números; el informe compara con datos |

**Comunes a todos los `check.sh`:** los del agente no pueden cambiar sus propias comprobaciones (deny sobre `check.sh`, el hook y las pruebas de aceptación), y cada ejercicio anota su costo real.

## Fase 13 · 🧩 Skills que valen la pena

**Estado:** disponible (1-1-2027). **Duración:** ~1.5 h. **Carpeta:** `skills-agentes/`. Sin requisitos y sin depender de un agente ni de una empresa. Escribir un skill propio se enseña en la 10a (03); aquí se eligen, se instalan y se comparan los de otros.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Qué es un skill y cómo elegirlo | Carga progresiva, los dos caminos de instalación, qué leer antes de fiarse | — |
| 01 | Menos código | El mismo encargo con y sin ponytail | las dos ramas cumplen el encargo y pasan sus pruebas |
| 02 | Método y memoria | Una corrección que sobrevive a la sesión (brainmaxxing); cuándo usar pstack, superpowers o los de Matt Pocock | la nota existe, está en el índice y otra sesión la aplica |
| 03 | Mejores interfaces | La misma página con y sin frontend-design; el detector de impeccable; las guías de modern-web-guidance | las dos páginas son un solo archivo y pasaron por el detector |
| — | Fichas | Nueve skills o colecciones: cómo funcionan, cuándo sí, cuándo no e instalación | — |

**Mantenimiento:** los comandos y las cifras cambian rápido; revisar las fichas cada pocos meses.

## Más ideas

| Taller | Nota |
|---|---|
| ☸️ **Kubernetes local** (kind / k3s) | Continuación natural de los ejercicios 08–09 de Podman con la misma `lab-app`. Montar kind sobre Podman rootless da guerra: hay que explorarlo antes |
| 🔁 **CI/CD con GitHub Actions** (o Forgejo Actions, libre) | Construir, escanear (la puerta de la fase 1), firmar y publicar `lab-app` en cada push |
| 🌿 **Git más allá de commit/push** | Un repo con historia preparada para practicar |
| 🐍 **Python moderno con uv** | Borrador en `uv-lab` |
| 🥟 **APIs con Bun + Elysia** | Borrador en `elysia-lab`; enlaza con Podman 06 |
| 🚀 **Terminal productiva** (Starship, fzf, zoxide, dotfiles) | Borrador en `starship-lab` |
| 🏗️ **Infraestructura como código** (OpenTofu) | Con el proveedor de Podman, o contra AWS Emulator si la fase 7 sale bien |
| 🤖 **Ansible** | Desplegar los Quadlet del ejercicio 11 en varias máquinas |
| 🐘 **PostgreSQL práctico** | SQL, índices, backups y réplicas, todo en contenedores |
| 🧠 **Desarrollo con agentes de IA en la terminal** | Flujo de trabajo con un asistente de código sobre un repo del lab |

## Rutas sugeridas

```text
Fundamentos     Bash y systemd ─► Git ─► Terminal productiva
Contenedores    Podman ─► Seguridad de contenedores ─► Observabilidad ─► Kubernetes local
Operación       Podman ─► Bash y systemd ─► Observabilidad ─► Ansible / CI/CD
Nube en local   Podman ─► AWS en local ─► Infraestructura como código
Automatización  Podman (01–10) ─► n8n ─► (Bash y systemd, para el despliegue)
Redes y ciber   Podman (01–02) ─► Redes Linux ─► Seguridad de redes ─► FortiGate + FortiAnalyzer
Programación    Fundamentos de Rust ─► Rust en producción ─► Rust e IA
```

## Mejoras transversales

- La base común de la [fase 0](#fase-0--base-común): herramientas compartidas, plantilla de taller y portada global.
- **Guía del facilitador** y **encuesta de salida** en cada taller, como en Podman.
- **Una revisión por edición** en `docs/revisiones/`: lo que se aprendió al impartirlo alimenta este roadmap.
