# Guía del facilitador

> Para quien imparte el taller: preparación, tiempos y costos.

## Preparación

- Haber hecho la 10a (pruebas primero, hooks, CI) y la 11 (pedir páginas). Este taller las da por sabidas.
- Bun, git, jq, curl y un agente de código. `bash scripts/doctor.sh` lo revisa.
- Presupuesto: los pedidos al agente cuestan entre 0.5 y 2 USD cada uno. Se apunta el costo real en cada ejercicio.

## Tiempos

Estimado: ~10 h en 4 sesiones. Se ajustan en el piloto.

## Errores típicos

- Poner las reglas deny **antes** de pedirle al agente la skill `verify`: la regla `Edit(/.claude/**)` le impide escribirla. Las reglas deny van al final.
- Un `check.sh` que solo corre `bun test`: pasa aunque el servidor no arranque. Tiene que usar la app de verdad.
- Probar un script de la línea solo en `lab/bodega`: en un worktree `.git` es un archivo, y tanto el freno (06) como el revisor (07) se rompían ahí. El del revisor falla en verde.
