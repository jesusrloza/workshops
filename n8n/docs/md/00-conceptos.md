# 00 · Conceptos: procesos, flujos y datos

> **Objetivo:** tener el vocabulario antes de tocar nada: qué es automatizar un proceso, cómo lo modela n8n (workflows, nodos, *items*), dónde encaja frente a otras herramientas y qué permite su licencia si quieres ofrecerlo como servicio.

**Tiempo:** 20 min de lectura · Sin comandos

## Qué es automatizar un proceso

Un **proceso** es una serie de pasos que alguien repite para conseguir un resultado: recibir un oficio, registrarlo, darle un folio, turnarlo al área que corresponde y avisar a quien lo envió. Casi siempre tiene:

- un **disparador**: lo que lo pone en marcha (llega un correo, alguien llena un formulario, son las 9:00);
- **pasos**: leer datos, decidir, copiar a otro sistema, avisar;
- **excepciones**: lo que se sale de lo normal (falta un dato, el sistema de destino no responde).

Automatizar es que una máquina haga los pasos repetitivos y deje a las personas las decisiones y las excepciones. No todo vale la pena: un proceso es buen candidato cuando se repite mucho, sigue reglas claras, toca varios sistemas y hoy se hace copiando y pegando. Una cuenta rápida, que usarás en el 15 para vender el proyecto:

```text
horas ahorradas al mes = veces al mes × minutos por vez ÷ 60
```

Un trámite que se registra 400 veces al mes a mano, con 6 minutos cada vez, son 40 horas al mes. Y la cuenta no incluye lo que más se nota: los errores de captura y los plazos que se vencen sin que nadie se entere.

## Cómo lo modela n8n

n8n representa cada proceso como un **workflow** (flujo de trabajo): un diagrama de **nodos** unidos por **conexiones**.

```text
  [ Disparador ] ──► [ Nodo ] ──► [ IF ] ──► [ Nodo ]     ← camino «sí»
   webhook,                         └──────► [ Nodo ]     ← camino «no»
   horario, correo…
```

| Pieza | Qué es | Ejemplo en el taller |
|---|---|---|
| **Workflow** | El proceso completo. Se guarda como un JSON | «Recepción de oficios» |
| **Nodo disparador** (*trigger*) | El primer nodo: decide cuándo arranca el flujo | Manual (01), Webhook (03), Schedule (04), correo (06) |
| **Nodo de acción** | Hace algo: llama a una API, escribe en una base, envía un correo | HTTP Request (03), Postgres (07) |
| **Nodo de lógica** | Decide o reordena: condiciones, ramas, uniones, bucles | IF, Switch, Merge (02), Loop Over Items (04) |
| **Ejecución** | Cada vez que el workflow corre. n8n guarda lo que entró y salió de cada nodo | Para depurar y para auditar |
| **Credencial** | Usuario, contraseña o token que usa un nodo, guardado cifrado | SMTP (06), Postgres (07) |
| **Expresión** | Un valor que se calcula al ejecutarse: `{{ $json.nombre }}` | Desde el 01 |

## Los datos: *items* de JSON

Entre nodo y nodo viaja una **lista de *items***. Cada *item* es un objeto JSON. Si un nodo lee tres solicitudes de una API, saca tres *items*, y el nodo siguiente **se ejecuta una vez por cada uno**:

```json
[
  { "folio": "OP-2026-0001", "remitente": "Comité vecinal Centro", "area": "Obras" },
  { "folio": "OP-2026-0002", "remitente": "Escuela Primaria 5", "area": "Educación" },
  { "folio": "OP-2026-0003", "remitente": "Particular", "area": "Tesorería" }
]
```

Esa es la idea que más cuesta al principio y la que más errores explica: «¿por qué me llegaron tres correos?» suele significar «el nodo recibió tres *items*». El 02 va entero de esto. Leer JSON con soltura (objetos, listas, anidación) es el requisito real del taller; `jq`, que ya usaste en otros talleres, ayuda a mirarlo desde la terminal.

## n8n frente a otras herramientas

| Herramienta | Dónde corre | Cobra por | Licencia |
|---|---|---|---|
| **n8n** | Tu servidor (o su nube) | Nada si lo alojas tú; su nube, por ejecuciones | *Sustainable Use License* (fair-code) |
| Zapier | Solo su nube | Tareas | Propietaria |
| Make | Solo su nube | Operaciones | Propietaria |
| Power Automate | Nube de Microsoft (y agente local) | Usuario o flujo | Propietaria |
| Node-RED | Tu servidor | Nada | Apache 2.0 (libre) |

Lo que hace a n8n interesante para una dependencia de gobierno o una empresa mediana es que **se aloja en casa**: los datos de los ciudadanos no salen a la nube de un tercero, no se paga por ejecución y se puede conectar a sistemas internos que no tienen salida a internet. Frente a Node-RED, que también se aloja en casa, n8n trae muchos más nodos para aplicaciones de oficina (correo, hojas de cálculo, bases de datos, IA) y su modelo de *items* encaja mejor con datos de negocio. Node-RED brilla en IoT.

## La licencia, si lo vas a vender

n8n **no es software libre**. Usa la *Sustainable Use License* (SUL), una licencia *fair-code*: el código es público y puedes usarlo y modificarlo, pero solo «para tus propios fines internos de negocio» o para uso personal o no comercial. Los archivos con `.ee.` en el nombre (funciones *enterprise*) tienen otra licencia, de pago.

Lo que dice la FAQ de n8n (revisada en diciembre de 2026) sobre los casos que te interesan:

| Caso | ¿Permitido? |
|---|---|
| Usar n8n dentro de tu empresa o dependencia | Sí |
| Consultoría: diseñar y construir workflows para clientes | Sí, si el cliente no entra a **tu** instancia |
| Instalar y mantener n8n **en el servidor del cliente**, cobrando por ello | Sí, mientras no ofrezcas también el alojamiento |
| Una plataforma donde tus clientes construyen sus propios flujos (SaaS) | No, sin licencia comercial |
| Cobrar por alojar la instancia de un cliente en **tu** servidor | Zona gris: preguntar a n8n (`license@n8n.io`) |

Por eso el producto de este taller es **consultoría más instalación en la infraestructura del cliente** (el 13 y el 15). Lee la licencia y la FAQ tú mismo antes de firmar un contrato: esto es un resumen, no asesoría legal.

La edición que usas, **Community**, trae casi todo. No trae SSO, integración con git, secretos externos ni *log streaming* (son de pago); el modo cola con *workers* sí viene. Registrándola gratis con un correo se desbloquean algunas funciones más (carpetas, depurar con datos fijados). El taller no lo necesita.

## Datos personales

Los procesos de una dependencia manejan nombres, domicilios, CURP o teléfonos de ciudadanos. En el taller todo es **sintético**: Villa Ejemplo, sus áreas y sus solicitudes son inventados. En un proyecto real, antes de automatizar pregunta qué ley de protección de datos aplica, quién es el responsable de los datos, dónde se guardarán las ejecuciones (n8n guarda lo que pasó por cada nodo) y cuánto tiempo. Lo retomas en el 14.

## El hilo del taller

Trabajas para la **Dirección de Trámites de Villa Ejemplo**, un municipio ficticio. Cada módulo le automatiza una pieza más:

```text
 01  instalar n8n                       02–05  aprender a mover y transformar datos
 06  avisos por correo                  07     registro en base de datos
 08  oficios en PDF y reportes en Excel 09     que nada se pierda si algo falla
 10  clasificar con IA                  11–12  trámite ciudadano y oficialía de partes completos
 13–14  instalarlo y operarlo en un servidor        15  el paquete para un cliente
```

Al final, cambia «dependencia» por «empresa» y «trámite» por «pedido» o «solicitud de compra»: el método es el mismo.

## Glosario

Los términos del taller están en el [glosario](glosario.md).
