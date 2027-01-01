# 00 · Por qué HTML, y cuándo quedarse en markdown

> **Objetivo:** saber cuándo conviene pedirle al agente una página en lugar de texto, qué hace buena a esa página y cómo comprobarla sin leerla entera.

Cuando le pides a un agente un plan, una revisión o una explicación, la respuesta por defecto es markdown: títulos, viñetas y bloques de código, uno detrás de otro. Para leer en orden funciona. Deja de funcionar en cuatro casos:

| El contenido… | Ejemplo | Lo que pierde el markdown |
|---|---|---|
| es **espacial** | un diff con notas al margen, un grafo de llamadas | la nota queda lejos de la línea que comenta |
| hay que **compararlo** | tres enfoques con las mismas cifras | lees el primero, olvidas sus números, lees el segundo… |
| hay que **sentirlo** | una animación, un arrastre, un easing | se describe, pero no se ve |
| hay que **decidirlo y devolverlo** | ordenar tickets, ajustar una configuración | contestas en prosa y el agente tiene que adivinar qué decidiste |

Un **solo archivo HTML**, sin build ni dependencias, resuelve esos casos: se abre en el navegador, se recorre, se pliega, se filtra, se toca y puede terminar con un botón que devuelve tu decisión al agente como texto. Además se comparte: lo mandas por chat y quien lo recibe no necesita nada instalado.

## Cuándo quedarse en markdown

HTML no siempre es mejor. Quédate en markdown cuando:

- **Lo va a leer o comparar un agente o `git diff`:** reglas (`AGENTS.md`), ADR, notas de una sesión. La fuente vive en el repo, en texto.
- **Cabe en una pantalla:** una respuesta de cinco líneas no necesita una página.
- **Es la conversación misma:** las preguntas y respuestas de ida y vuelta.

La regla práctica: **markdown para lo que lee la máquina, HTML para lo que leen las personas**. Y la fuente siempre en el repo.

## Lo que hace buena a una página

En la sesión 1 del catálogo, cuatro pruebas sin indicaciones de estilo dieron cuatro aspectos distintos, y en dos de ellas había fallos: textos encimados en un diagrama y código cortado con barra horizontal. El contenido, en cambio, fue bueno en las cuatro. Por eso cada pedido del taller lleva el **bloque de estilo** ([`material/estilo.txt`](../../material/estilo.txt)) y comparte estas reglas:

1. **Un solo archivo, sin red.** Nada de CDN ni fuentes externas: se abre igual dentro de un año y sin internet.
2. **Modo oscuro** con `prefers-color-scheme`.
3. **Nada de menos de 11 px.** Los mini-diagramas tienden a encogerse hasta no leerse.
4. **Lo que el agente afirma, con su fuente:** `archivo:línea` cuando cita código.

## Pedir marcas para comprobarla

Una página de 20 KB no se revisa a ojo en un minuto. Pero sí puedes pedirle al agente que deje **marcas** en el HTML, atributos `data-*` que un script sabe leer:

```text
- cada enfoque va en un elemento con data-enfoque="nombre-corto";
- dentro de cada enfoque, cada cifra va en un elemento con data-criterio="lineas" (los mismos en todos);
- cuando cites código que ya existe, escribe la ruta y la línea dentro de <code>, así: src/servidor.ts:12.
```

El navegador no las muestra. [`scripts/revisar.py`](../../scripts/revisar.py) sí las lee y comprueba lo que a ti te costaría: que los enfoques se pueden comparar (los mismos criterios en todos), que cada cita `archivo:línea` existe de verdad en el repo y que cada nota de una revisión apunta a una línea que el PR cambia. Así revisas **lo que importa** (¿tiene razón?) y dejas lo mecánico (¿lo que cita existe?) a un script.

Es la misma idea de toda la serie de agentes: no basta con pedir, hay que **comprobar**. Una cita inventada no se nota al leer; el script la encuentra en milisegundos.

## Cuánto cuesta

Cifras reales de este taller, con `claude -p` sobre el repo de práctica:

| Pedido | Costo | Tiempo |
|---|---|---|
| Tres enfoques lado a lado (01) | 0.90 USD | 3 min |
| Plan de implementación (01) | 1.02 USD | 3 min |
| Revisión de un PR (02) | 0.84 USD | 2.5 min |
| Explicación del PR (02) | 0.92 USD | 3 min |
| Los 31 pedidos del catálogo | 0.34–1.80 USD cada uno | 1–7.5 min |

Una página cuesta más que una respuesta en texto (lee más código y escribe más), pero se lee en una fracción del tiempo y la puedes reenviar sin explicarla.

## La ruta del taller

| # | Módulo | Familias del catálogo | Qué comprueba |
|---|---|---|---|
| 00 | Por qué HTML (esta página) | — | — |
| [01](../../exercises/01-explorar/README.md) | Explorar opciones: enfoques y plan | Explorar y planear | comparables, hitos verificables, citas reales |
| [02](../../exercises/02-revisar/README.md) | Revisar: PR anotado y su explicación | Revisar y entender código | cada nota en una línea del diff |
| 03 | [Entender código](../../exercises/03-entender/README.md) | Revisar y entender código | Las rutas y líneas citadas existen |
| 04 | [Diagramas e ilustraciones](../../exercises/04-diagramas/README.md) | Diagramas e ilustraciones | Ningún texto fuera de su forma; cada SVG funciona suelto |
| 05 | [Prototipos y animación](../../exercises/05-prototipos/README.md) | Prototipar, Diseñar | Respeta el movimiento reducido; dice qué decidió y qué pregunta |
| 06 | Investigar y explicar | Investigar y aprender | (en construcción) |
| 07 | Reportes, planes y presentaciones | Reportar, Presentar | (en construcción) |
| 08 | Editores desechables | Editores desechables | (en construcción) |
| 09 | Descubrir lo que no sabes | Lo que no sabes | (en construcción) |
| 10 | Sistema de diseño propio y reto final | Diseñar | (en construcción) |

Mientras tanto, el [catálogo](../../catalogo/index.html) ya sirve para trabajar: 31 tipos de pedido, cada uno con su prompt.

## Fuente

Los patrones vienen de [«The unreasonable effectiveness of HTML»](https://thariqs.github.io/html-effectiveness/) (Apache 2.0), adaptados y traducidos. Términos en el [glosario](glosario.md).
