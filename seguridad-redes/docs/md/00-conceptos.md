# 00 · Conceptos: pensar como atacante y como defensa

> **Objetivo:** tener el vocabulario y las reglas del juego antes de tocar nada: qué se protege, por dónde se ataca, cómo se ordena una defensa y qué puedes hacer (y qué no) con lo que aprendas aquí.

**Tiempo:** 15 min de lectura · Sin comandos

## Qué se protege: la tríada CIA

Casi todo en seguridad se reduce a proteger tres propiedades de la información y de los sistemas. Se conocen por sus iniciales en inglés:

| Propiedad | Qué significa | Ataque típico | En el taller |
|---|---|---|---|
| **Confidencialidad** (*Confidentiality*) | Solo la lee quien debe | Capturar tráfico en claro, robar credenciales | TLS (07), VPN (08 y 09) |
| **Integridad** (*Integrity*) | Nadie la cambia sin que se note | Suplantar un DNS o un router (*spoofing*), modificar en tránsito | Certificados (07), ataques de red (13) |
| **Disponibilidad** (*Availability*) | Funciona cuando se necesita | Inundar un servicio, agotar el DHCP | Límites de tasa (05) |

Cada control del taller defiende una o varias. Y a veces chocan: un firewall muy estricto protege la confidencialidad y puede romper la disponibilidad de un servicio legítimo. Por eso cada ejercicio comprueba que lo que tiene que funcionar sigue funcionando.

## Por dónde se ataca: la superficie de ataque

La **superficie de ataque** es todo lo que un atacante puede tocar: cada equipo que responde, cada puerto abierto, cada servicio y su versión, cada cuenta, cada red a la que se llega. Cuanto más pequeña, menos sitios que vigilar y que mantener al día.

El primer ejercicio la mide desde fuera y desde dentro con `nmap`, y el resto del taller la va reduciendo: cerrar puertos que nadie usa, separar redes que no tienen por qué hablarse y no publicar más de lo necesario.

## Cómo se defiende: en profundidad

Ningún control es perfecto, así que se ponen **varias capas**, de forma que el fallo de una no lo deje todo abierto. Es la **defensa en profundidad**. En la oficina del taller:

```text
  internet ──[ firewall perimetral ]── DMZ ──[ firewall de host ]── srv ──[ servicio con TLS, actualizado ]
                    (03, 04)                       (02)                        (07)
                         └──────────── y en todas: logs, IDS y alguien que los mire (05, 11, 12)
```

Dos principios la acompañan:

- **Mínimo privilegio:** cada equipo, servicio o persona tiene solo el acceso que necesita. Un servidor web no necesita llegar a los PCs de la oficina.
- **Denegar por defecto:** se permite lo que se conoce y se necesita, y todo lo demás se bloquea (una *lista blanca*). Lo contrario (bloquear lo malo que conoces) deja pasar lo malo que todavía no conoces.

Y una idea más reciente, **zero trust** (confianza cero): no fiarse de un equipo por estar "dentro" de la red. Lo verás en el 14.

## El mapa del atacante: MITRE ATT&CK

[MITRE ATT&CK](https://attack.mitre.org/) es un catálogo público de cómo atacan los atacantes reales, ordenado por **tácticas** (el objetivo de cada fase) y **técnicas** (cómo lo consiguen). Es el vocabulario común entre quien ataca en un ejercicio (*red team*) y quien defiende (*blue team*). Algunas tácticas que verás:

| Táctica | Qué busca el atacante | Ejemplo de técnica | Módulo |
|---|---|---|---|
| Reconocimiento (*Reconnaissance*) | Saber qué hay antes de actuar | Escaneo activo (T1595) | 01 |
| Descubrimiento (*Discovery*) | Una vez dentro, ver la red | Escaneo de servicios de red (T1046) | 01 |
| Acceso con credenciales (*Credential Access*) | Robar usuarios y contraseñas | Fuerza bruta (T1110), captura de tráfico (T1040) | 06, 12 |
| Movimiento lateral (*Lateral Movement*) | Pasar de un equipo a otro | Servicios remotos como SSH (T1021) | 03, 06 |
| Mando y control (*Command and Control*) | Controlar el equipo comprometido desde fuera | Túneles por DNS (T1071.004) | 12 |

No hace falta memorizarlo. Sirve para dos cosas: para nombrar lo que ves en un log o en un informe, y para preguntarte, en cada defensa, qué técnica concreta está frenando.

## Ética y ley

Las herramientas de este taller son las mismas que usa un atacante. Por eso, la regla del taller va por escrito:

> **Todo escaneo, captura o ataque se hace solo contra el laboratorio propio**: los contenedores `rl-*` de tu máquina, en redes aisladas que no salen a ninguna parte.

- **Escanear o entrar sin permiso es delito en casi todos los países**, aunque "solo mires" y aunque no rompas nada. El Convenio de Budapest sobre ciberdelincuencia (2001) armoniza estos delitos entre los países que lo han firmado, y cada país tiene los suyos en su código penal.
- **El permiso se pide por escrito y antes**, y dice qué equipos, qué pruebas y en qué fechas. En una empresa, un escaneo no autorizado de la red interna también es motivo de despido, aunque sea "para ayudar".
- **Las redes de la universidad, del trabajo, de una cafetería o de tu proveedor no son tu laboratorio**, aunque estés conectado a ellas. Ni siquiera para "probar un momento".
- **Nada de equipos reales**: ni firewalls, ni analizadores de logs, ni consolas en la nube de ninguna organización, ni sus configuraciones, logs, certificados o credenciales, aunque tengas acceso por tu trabajo. Todo lo de este taller tiene su copia de juguete en el laboratorio.
- Si **descubres un fallo** en un sistema ajeno sin buscarlo, se avisa al responsable por el canal que tenga (muchas organizaciones publican uno para esto, a veces en `/.well-known/security.txt`) y no se explota.

El taller está pensado para que no tengas que salir del laboratorio en ningún momento: todo lo que hay que atacar, está dentro.

## El laboratorio

Es el mismo de Redes Linux: cada equipo es un contenedor `rl-*` con su propia red, y las redes de Podman hacen de switches. Este taller usa una imagen más grande, `localhost/rl-sec:1`, que parte de `rl-net:1` y le añade las herramientas de seguridad (la construyes en el ejercicio 01). Los scripts (`equipo.sh`, `red.sh`, `topologia.sh`, `cleanup.sh`) son los de Redes Linux con esa imagen, y `escenario.sh` reconstruye la oficina tal como queda al final de cada ejercicio de este taller.

A la oficina se suma un equipo nuevo en la internet simulada: `atacante` (`198.51.100.66`).

## Glosario

Los términos del taller están en el [glosario](glosario.md).
