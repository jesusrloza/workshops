# Investigación 04 · Arquitectura, despliegue y costos en la nube

> Fecha de la investigación: 17-12-2026. Precios en USD de AWS en `us-east-1` salvo que se diga otra cosa. Todos los enlaces se abrieron ese día (o se consultaron con `gh`/`curl`).

## Resumen

1. En AWS, lo caro casi nunca es la CPU: lo son la salida de datos (0,09 $/GB), el NAT Gateway (0,045 $/h y 0,045 $/GB), las IPv4 públicas (0,005 $/h) y los logs (0,50 $/GB ingerido).
2. Una API pequeña siempre encendida cuesta ~16 $/mes en EC2 `t4g.small`, ~56 $/mes en Fargate con ALB y ~6 € en un VPS de Hetzner (si hay stock).
3. App Runner ya no acepta clientes nuevos; AWS recomienda ECS Express Mode.
4. Casos reales: 37signals (de 3,2 M$/año a ~1,3 M$; >10 M$ en 5 años), Maestra (−60–70 % en 2026), Prime Video (−90 % al juntar un flujo distribuido).
5. La eficiencia del lenguaje ahorra dinero: Grab bajó de 20 a 4,5 núcleos (Go→Rust); Anthropic, −70 % de CPU y −80 % de memoria por petición (Python→Rust).
6. Patrones que un agente debe respetar: monolito modular primero, ADR por decisión, 12-factor, imagen mínima, escalar a cero solo si la carga es intermitente.
7. AWS Emulator va por la v1.0.1299 (17-12-2026), con varias versiones al día y un 77,6 % de pruebas de fidelidad en verde.
8. Funciona en contenedor (Dockerfile oficial) y hay informes de uso con Podman, con un fallo abierto al reiniciar.
9. Para estimar costes sin cuenta: la calculadora pública y los archivos de precios públicos de AWS. Infracost y el MCP de precios de AWS exigen cuenta o credenciales.
10. Propuesta: el curso enseña a que el agente estime el coste mensual de su propia arquitectura con un script y una foto de precios, y lo compare con una alternativa.

## Tabla: costos que sorprenden

| Concepto | Precio | Región | Fecha del dato | Fuente |
|---|---|---|---|---|
| Salida a Internet (egress) | 0,09 $/GB los primeros 10 TB/mes, «después del free tier global» | us-east-1 | 16-12-2026 | Price List, `AWSDataTransfer` (oficial) |
| NAT Gateway | 0,045 $/h por AZ + 0,045 $/GB procesado (≈ 32,85 $/mes por AZ sin tráfico) | us-east-2 (ejemplo de la página) | 17-12-2026 | Página de precios de VPC (oficial) |
| IPv4 pública (en uso u ociosa) | 0,005 $/h (≈ 3,65 $/mes) | todas las regiones comerciales | 14-12-2026 | Price List `AmazonVPC` y página de VPC (oficial) |
| Application Load Balancer | 0,0225 $/h (≈ 16,43 $/mes) + 0,008 $/LCU-h | us-east-1 | 17-12-2026 | Price List `AWSELB` (oficial) |
| CloudWatch Logs, ingesta | 0,50 $/GB (clase Standard) | us-east-1 | 11-12-2026 | Price List `AmazonCloudWatch` (oficial) |
| CloudWatch Logs, almacenamiento | 0,03 $/GB-mes (retención por defecto: nunca expira) | us-east-1 | 11-12-2026 | Price List `AmazonCloudWatch` (oficial) |
| Lambda | 0,20 $/M peticiones + 0,0000166667 $/GB-s (x86); 0,0000133334 $/GB-s (Arm) | us-east-1 | 17-12-2026 | Price List `AWSLambda` (oficial) |
| Fargate | 0,04048 $/vCPU-h + 0,004445 $/GB-h (x86); Arm: 0,03238 y 0,00356 | us-east-1 | 17-12-2026 | Price List `AmazonECS` (oficial) |
| App Runner | 0,064 $/vCPU-h + 0,007 $/GB-h; **cerrado a clientes nuevos** | us-east-1 | 11-09-2026 | Price List `AWSAppRunner` y guía de App Runner (oficial) |
| EC2 `t4g.small` (2 vCPU, 2 GiB) | 0,0168 $/h (≈ 12,26 $/mes, sin EBS ni IPv4) | us-east-1 | 17-12-2026 | Mapa de precios de EC2 de aws.amazon.com (oficial) |
| EC2 `t4g.micro` (2 vCPU, 1 GiB) | 0,0084 $/h (≈ 6,13 $/mes) | us-east-1 | 17-12-2026 | Ídem |
| Hetzner CX23 (2 vCPU, 4 GB, 40 GB, 20 TB) | 5,99 €/mes sin IVA, IPv4 incluida; **«no disponible»** al consultar | UE | 17-12-2026 | hetzner.com/cloud/cost-optimized (oficial del proveedor) |
| Hetzner CPX22 (2 vCPU, 4 GB, 80 GB) | 19,99 €/mes (FSN1/NBG1), 16,99 € (HEL1); **«no disponible»** | UE | 17-12-2026 | hetzner.com/cloud/regular-performance |

Cuentas de ejemplo (730 h/mes, sin impuestos):

- **API siempre encendida, 1 vCPU y 2 GB:**
  - Fargate x86 + ALB + 1 IPv4: 36,04 + 16,43 + 3,65 ≈ **56 $/mes**.
  - Si las tareas van en subredes privadas con NAT en 2 AZ, suma ~65,70 $ más: **~122 $/mes**, antes de mover un solo GB.
  - EC2 `t4g.small` + 1 IPv4: 12,26 + 3,65 ≈ **16 $/mes** (más EBS, no consultado).
  - Hetzner CX23: **5,99 €/mes**, con 20 TB de tráfico incluido.
- **1 TB de salida a Internet:** (1024 − 100) × 0,09 ≈ **83 $** en AWS. En Hetzner entra en los 20 TB incluidos.
- **Logs habladores:** 10 GB/día de logs = 300 GB/mes × 0,50 = **150 $/mes** solo de ingesta.
- **Lambda, carga baja:** 1 M peticiones × 100 ms × 512 MB = 50 000 GB-s ≈ **1,03 $/mes** antes del free tier. Aquí Lambda gana con claridad.

Notas:
- Las cuentas nuevas reciben 100 $ en créditos (hasta 200 $ con actividades). El plan gratuito dura 6 meses o hasta gastar los créditos ([guía de Billing, oficial](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/free-tier.html)).
- Hetzner subió precios el 1-4-2026 para productos nuevos y existentes ([comunicado, 23-02-2026, oficial](https://www.hetzner.com/pressroom/statement-price-adjustment)). Al consultar, todos los planes cloud salían como «no disponibles».

## 1. Costes de AWS y marcos de referencia

**Fuentes de precios (oficiales):**
- Archivos públicos de la Price List, sin credenciales: `https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/<Servicio>/current/us-east-1/index.json`. Cada uno trae su `publicationDate`. Se usaron `AmazonVPC`, `AmazonCloudWatch`, `AWSLambda`, `AmazonECS`, `AWSAppRunner`, `AWSDataTransfer` y `AWSELB`.
- [Uso de la Price List Bulk API](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/using-the-aws-price-list-bulk-api.html) — AWS, oficial. La vía por API (`aws pricing …`) sí pide credenciales; la descarga directa, no.
- [Precios de Amazon VPC](https://aws.amazon.com/vpc/pricing/) — AWS, oficial. NAT por AZ y por hora, IPv4 a 0,005 $/h en todas las regiones comerciales.
- [Disponibilidad de App Runner](https://docs.aws.amazon.com/apprunner/latest/dg/apprunner-availability-change.html) — AWS, oficial. Cerrado a clientes nuevos; sin funciones nuevas; alternativa: ECS Express Mode (Fargate + ALB + autoescalado; sin cargo extra, pagas los recursos).

**Marcos:**
- [Pilar de optimización de costes, Well-Architected](https://docs.aws.amazon.com/wellarchitected/latest/cost-optimization-pillar/welcome.html) — AWS, oficial. Cuatro áreas:
  1. gestión financiera (saber cuánto debe costar *antes* de que corra);
  2. visibilidad del gasto (incluye **planificar la transferencia de datos**, COST04);
  3. recursos eficientes (servicio, tamaño y modelo de precio);
  4. optimización continua.
- [FinOps Framework](https://www.finops.org/framework/) — FinOps Foundation, oficial. Póster v3 de marzo de 2026. Fases *Inform, Optimize, Operate*. Seis principios, entre ellos «cada uno es dueño de su uso». La IA aparece como categoría de tecnología y hay temas «AI FinOps». La especificación de datos es FOCUS.

## 2. Casos públicos

**Salir de la nube:**
- [Ahorro de la salida de la nube: más de 10 M$ en 5 años](https://world.hey.com/dhh/our-cloud-exit-savings-will-now-top-ten-million-over-five-years-c7d9b5bd) — David Heinemeier Hansson (37signals), 17-10-2024. Primaria. Gasto en AWS de 3,2 M$/año; ~700 k$ en hardware Dell; ahorro de casi 2 M$/año; mismo equipo.
- [Cinco mil dólares al día por perder la salida de S3](https://world.hey.com/dhh/it-s-five-grand-a-day-to-miss-our-s3-exit-b8293563) — DHH, 26-03-2025. Primaria. S3 costaba ~1,5 M$/año. Pure Storage: ~1,5 M$ más <1 M$ de soporte en 5 años. AWS ofrece una ventana de 60 días de salida gratis a quien se va del todo.
- [Maestra deja AWS y baja un 60–70 % la factura](https://www.techtarget.com/news/maestra-leaves-aws-sees-60-70-drop-in-infrastructure-bills/875543/) — James Alan Miller, TechTarget, 29-11-2026. Secundaria. De AWS a bare metal en Leaseweb, 7 meses, ~100 servidores. Un tercio del ahorro vino de consolidar cargas; dos tercios, de la diferencia de precio. Advierte: no cuenta horas del equipo y exige más operación.

**Cambiar la arquitectura:**
- Prime Video, monitor de audio y vídeo (marzo de 2023). El post original de primevideotech.com ya **redirige** y no se pudo leer. Fuente usada: [6 lecciones del caso Prime Video](https://www.networkworld.com/article/972298/6-lessons-from-the-amazon-prime-video-serverless-vs-monolith-flap.html) — Neal Weinberg, Network World, 31-05-2023. Secundaria. Step Functions + Lambda + S3 topaba al 5 % de la carga prevista. Al pasarlo a un solo proceso en ECS, los costes de infraestructura bajaron más de un 90 %. Lección: las llamadas «charlatanas» a almacenamiento se pagan.

**Eficiencia del lenguaje:**
- [Counter service: cómo lo reescribimos en Rust](https://engineering.grab.com/counter-service-how-we-rewrote-it-in-rust) — equipo Integrity Data Platform de Grab, 20-06-2025. Primaria. A ~1000 QPS: 20 núcleos en Go frente a 4,5 en Rust. Ahorro anunciado del 70 % (el texto también dice 80 % y 50 %: cifras poco consistentes). Latencia P99 similar.
- [Migrating our Messages API to Rust](https://www.anthropic.com/research/migrating-api-to-rust) — Lance Martin y otros, Anthropic, 25-11-2026. Primaria. ~70 % menos CPU y >80 % menos memoria por petición; ~20 % menos tiempo al primer token. El cuello de botella fue **verificar**, no generar. Comparaban con tráfico real en sombra; la coincidencia subió del 24 % al 99,6 %. Encontraron >100 aserciones debilitadas por los agentes. Muy útil para el curso.

## 3. Patrones de arquitectura que el agente debe respetar

- **Monolito primero, y modular.** [MonolithFirst](https://martinfowler.com/bliki/MonolithFirst.html) — Martin Fowler, 03-06-2015. Oficial del autor. Los sistemas con microservicios desde el día uno suelen sufrir. Mejor un monolito modular y extraer servicios cuando los límites se estabilicen.
- **Límites que se comprueban.** [Deconstructing the Monolith](https://shopify.engineering/deconstructing-monolith-designing-software-maximizes-developer-productivity) — Kirsten Westeinde, Shopify, 21-02-2019. Primaria. Componentes por dominio, cada uno con API pública y sus datos; una herramienta (Wedge) marca llamadas que cruzan límites.
- **ADR por decisión.** [adr.github.io](https://adr.github.io/) (origen: Michael Nygard, 2011) y [Proceso de ADR, AWS Prescriptive Guidance](https://docs.aws.amazon.com/prescriptive-guidance/latest/architectural-decision-records/adr-process.html). Oficiales. Estados: Proposed, Accepted, Rejected, Superseded. Un ADR aceptado no se edita: se reemplaza. En revisión de código, se cita el ADR que el cambio viola. Plantilla MADR: última versión 4.0.0 (17-09-2024, GitHub `adr/madr`).
- **12-factor.** [12factor.net](https://12factor.net/) — Adam Wiggins. Config en el entorno, logs a stdout, procesos sin estado, *port binding*, arranque y parada rápidos. El texto se abrió en GitHub (`twelve-factor/twelve-factor`, CC-BY-4.0, creado en octubre de 2024).
- **Imagen mínima y binario único.** Menos RAM y arranque rápido = tareas más pequeñas (Fargate cobra por GB-h) y mejor escalado a cero. Los casos de Grab y Anthropic dan la cifra.
- **Escalar a cero solo si hay huecos.** Lambda cobra por uso y gana con carga baja (≈1 $/mes en el ejemplo). Con carga continua, Fargate o EC2 salen más baratos. Prime Video es el contraejemplo de serverless a escala con mucho I/O.

## 4. AWS Emulator: estado al 17-12-2026

**Fuentes:**
- [Test your applications against AWS locally with AWS Emulator](https://aws.amazon.com/blogs/aws/test-your-applications-against-aws-locally-with-aws-emulator/) — Daniel Abib, AWS News Blog, 11-11-2026. Oficial.
- [Repositorio aws/aws-emulator](https://github.com/aws/aws-emulator) — AWS. Oficial. CC0-1.0 (el código de `vendor/` es Apache 2.0). ~11 000 estrellas, ~610 issues abiertos.
- [Guía de usuario](https://docs.aws.amazon.com/emulator/latest/userguide/what-is-service.html): páginas [Docker](https://docs.aws.amazon.com/emulator/latest/userguide/getting-started-docker.html), [comandos](https://docs.aws.amazon.com/emulator/latest/userguide/cli-reference.html) y [versiones](https://docs.aws.amazon.com/emulator/latest/userguide/versioning.html). Oficiales.
- [AWS Emulator en la práctica](https://builder.aws.com/content/3M3qSo4KH3KNMJdJ6SExYVuylnA/aws-emulator-in-practice-test-aws-on-your-machine-with-no-account-and-no-cost) — Guilherme Benfica, 13-11-2026. Secundaria.
- [Primeras pruebas](https://cloudsecurityinpractice.com/en/2026/11/16/aws-emulator-first-hands-on-tests/) — Francisco Sepúlveda, 16-11-2026. Secundaria. Probó la v1.0.341: S3, DynamoDB y SQS bien; el cifrado y el bloqueo de acceso público de S3 se guardan pero no se aplican.
- [xSAVIKx/aws-emulator-docker](https://github.com/xSAVIKx/aws-emulator-docker) — comunitaria, no oficial. Imagen multiarquitectura firmada con cosign y con SBOM. Para Podman indica `--userns=keep-id`.

**Hechos clave:**
- **Versión:** última v1.0.1299 (17-12-2026 15:32 UTC). Salen **varias versiones al día**. `versions.json` lista 210 versiones descargables.
- **Fijar versión:** `https://downloads.aws.com/aws-emulator/packages/aws-emulator/LTS/aws-emulator-<versión>-1-x86_64.rpm` (y `.deb`, `aarch64`/`arm64`). Los arreglos de seguridad solo llegan a la última versión.
- **Instalación:** RPM o DEB en Linux (el RPM pesa ~244 MiB). En macOS y Windows, Docker con el Dockerfile oficial: `amazonlinux:2023-minimal` + `ADD` del RPM + `USER 1000`. No hay imagen oficial publicada. Compilar desde el código pide **≥100 GB** de disco: descartado.
- **Uso:** HTTPS en `127.0.0.1:9297`. Al arrancar crea credenciales, `config` y `ca.pem` en `~/.aws/emulator/9297/`. Cuenta única `000000000000`. Claves que empiezan por `EMULATOR`. Exige firma SigV4. Salud: `GET /__admin/health`. Opciones útiles: `--idle-timeout`, `--telemetry off`, `-p 0`.
- **Contenedor:** la doc pide `--memory=2g`. Si se pasa, sale con código 137 y se pierde el estado. Hay que publicar el puerto solo en `127.0.0.1`.
- **Estado en memoria:** se pierde al parar.
- **Telemetría activada por defecto.** Para un taller offline y sin datos fuera: `EMULATOR_TELEMETRY=off` o `[telemetry] enabled = false` en `~/.aws/emulator/config.toml`.
- **Fidelidad (v1.0.1299):** el `scores.json.gz` de la versión trae 69 723 pruebas: 54 088 en verde (**77,6 %**), en 380 servicios. Por servicio (cálculo propio, agrupando por la etiqueta de servicio):

  | Servicio | En verde | | Servicio | En verde |
  |---|---|---|---|---|
  | DynamoDB | 93 % | | Lambda | 82 % |
  | API Gateway | 92 % | | S3 | 81 % |
  | EventBridge | 90 % | | IAM | 79 % |
  | Step Functions | 89 % | | ECS | 77 % |
  | SQS / SNS / CloudWatch | 88 % | | EC2 | 61 % |
  | CloudWatch Logs | 87 % | | **CloudFormation** | **35 %** |
  | Secrets Manager | 86 % | | | |

- **Lambda:** ejecuta funciones ZIP en runtimes gestionados, con huecos abiertos. Ejemplos: `provided.al2023` falla (#539), problemas con Node 20/22 (#715, #752, #833) y un pool compartido de 2 GiB que serializa invocaciones (#516). Python no se comprobó.
- **Podman:** hay un issue abierto (#631, 23-11-2026): con la carpeta montada, el segundo arranque falla con `Operation not permitted`. Solución: borrar y recrear `~/.aws/emulator/9297` antes de cada arranque.
- **Límites:** no evalúa IAM ni políticas de recursos (lo que AWS deniega puede pasar en local). Sin varias cuentas ni regiones. Lo no implementado devuelve **501**. No acepta pull requests: lo mantienen agentes.
- **Para agentes:** `aws agent-toolkit add-skill --skill-name aws-emulator` (AWS CLI ≥ 2.35.0). Modo embebido solo para el SDK de Rust (crate `aws-emulator-embedded`).

**Alternativas:**
- **moto** (Apache-2.0, v5.2.7 del 07-12-2026). Modo servidor: `pip install moto[server]` y `moto_server` (puerto 5000), o imagen `motoserver/moto`. [Docs](https://docs.getmoto.org/en/latest/docs/server_mode.html), oficial.
- **LocalStack:** desde la 2026.3.0 (23-03-2026) exige token para arrancar. El bypass terminó el 06-04-2026. Existe un plan Hobby gratis para uso no comercial. El repo `localstack/localstack` está **archivado**. [Notas de la versión](https://blog.localstack.cloud/localstack-for-aws-release-2026-03-0/), oficial.

## Plan actualizado del taller AWS Emulator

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

## Qué debería enseñar el curso de agentes

**Lecciones:**
1. **El coste es un requisito no funcional.** Se escribe antes de construir, como la latencia (Well-Architected, COST01).
2. **Las cuatro trampas:** NAT, IPv4, egress y logs sin retención. El agente debe nombrarlas siempre.
3. **Monolito modular + ADR por defecto.** Un servicio nuevo, una cola o una región nueva necesitan un ADR aceptado.
4. **Lo barato depende de la forma de la carga.** Intermitente: Lambda. Continua: contenedor o VM. Estable y grande: VPS o bare metal (37signals, Maestra).
5. **Eficiencia = dinero.** Medir CPU y RAM por petición y pasarlas a $/mes (Grab, Anthropic).
6. **Verificar, no fiarse.** El agente puede debilitar pruebas (caso Anthropic). Los checks deben ser externos al agente.
7. **Probar en local a coste cero** (AWS Emulator), sabiendo qué no prueba (IAM).

**Ejercicios verificables:**
- **E1 · Propón y estima.** El agente recibe requisitos (p. ej. 50 req/s de media, 1 TB/mes de salida, 5 GB/día de logs). Entrega `arquitectura.md`, un ADR y `uso.yaml`. El script `costes.py` (foto de precios fija, offline) calcula el total. *Check:* el YAML valida contra un esquema y el total coincide con el script (±1 %).
- **E2 · Compara con una alternativa.** La misma carga en dos diseños: Fargate+ALB+NAT frente a EC2 o VPS. *Check:* el informe tiene dos totales, la diferencia y un ADR con la elección justificada.
- **E3 · Caza de trampas.** Un plan de OpenTofu con NAT en 3 AZ, IPv4 en cada tarea y logs sin retención. *Check:* el agente lista exactamente las trampas sembradas; su arreglo baja el total por debajo de un umbral.
- **E4 · Límites del monolito.** El agente añade una función sin cruzar límites. *Check:* un linter de imports (p. ej. import-linter o reglas de módulos de Rust) pasa y no hay ADR roto.
- **E5 · 12-factor.** *Check:* la app lee la config del entorno, escribe logs a stdout, para limpio con SIGTERM en menos de 5 s y la imagen pesa menos de X MB.
- **E6 · Eficiencia.** El mismo endpoint en Python y en Rust (enlaza con el taller de Rust). Se mide RSS y CPU con una carga fija. *Check:* el script pasa la medida a $/mes en Fargate y el informe cuadra.
- **E7 · Guardarraíl en CI.** Un umbral de presupuesto hace fallar el PR si el total sube más de un N %. Puede ser con nuestro script o con Infracost (pide token).

**Herramientas para estimar:**
- [Calculadora de la consola (Billing)](https://docs.aws.amazon.com/cost-management/latest/userguide/pricing-calculator.html) — AWS, oficial. Pide cuenta y tiene API. *Workload estimates* gratis; *bill estimates*, 5 gratis al mes y luego 2 $ cada una. La calculadora pública no pide cuenta, pero no tiene API.
- [Infracost](https://github.com/infracost/infracost) — Apache-2.0. CLI nuevo `infracost/cli` v2.24.0 (09-12-2026): Terraform, Terragrunt, CloudFormation y CDK. Tiene *agent skills* para Claude Code y Cursor (`iac-generation`, `scan`, `price-lookup`). **Pide `infracost auth login`** o un token en CI.
- [AWS Pricing MCP Server](https://github.com/awslabs/mcp/tree/main/src/aws-pricing-mcp-server) — awslabs, oficial. Consulta precios y analiza proyectos CDK/Terraform. **Pide credenciales de AWS** con `pricing:*`. AWS avisa de que el agente puede construir mal los filtros. Hay otro: `billing-cost-management-mcp-server`.
- **Opción sin cuenta para el curso:** los JSON públicos de la Price List + un script propio. Es reproducible, offline y verificable.

## Dudas y cosas que no pude verificar

- **NAT Gateway en us-east-1:** la página oficial da el ejemplo de us-east-2 (0,045 $). El JSON de us-east-1 está dentro del archivo de EC2 (varios GB) y no lo bajé. Se asume el mismo precio.
- **No consulté:** el precio de EBS, la transferencia entre AZ ni el *always free* de Lambda.
- **Fecha exacta del cierre de App Runner:** la página que abrí no da la fecha. El buscador dice 30-04-2026.
- **Hetzner:** todos los planes cloud salían «no disponibles». La página de docs con la tabla de subidas devolvió 404. Los precios pueden cambiar o no poder contratarse.
- **Prime Video:** el post original redirige a aboutamazon.com y no lo pude leer. La cita va por Network World.
- **La Register** (37signals, 2025) y **la cobertura secundaria de Anthropic** bloquean bots. Usé las fuentes primarias.
- **Grab** da cifras de ahorro poco consistentes entre sí (50/70/80 %).
- **Fidelidad por servicio:** es un cálculo propio sobre `scores.json`. Una prueba con varios servicios cuenta en cada uno. La página oficial de fidelidad puede agruparlas de otra forma.
- **No probé** AWS Emulator con Podman rootless en esta sesión. Lo dicho viene del issue #631 y del repo comunitario. Tampoco comprobé Lambda con Python ni el arranque sin red.
- **Ritmo de versiones:** con varias al día, conviene revisar la versión fijada antes de escribir el taller.
- **Casos 2025–2026 de salida de la nube:** el resto de los que encontré (GEICO y otros) venían de blogs de proveedores con intereses. No los incluí.
