# Soluciones · 01

Tus valores dependen de tu red. [`respuestas.sh`](respuestas.sh) los calcula con los mismos comandos del ejercicio (míralo: es un buen cheat sheet de `ip` + `awk`).

**1.**
```console
$ ss -Huln | grep -cE '(0\.0\.0\.0|\[::\]|\*):'
3
```
`-H` quita la cabecera; `grep -c` cuenta las líneas.

**2.**
```console
$ ip -4 -o addr show dev enp1s0 | awk '{print $4}' | cut -d/ -f1
192.168.1.37
```

**3.**
```console
$ curl -s ifconfig.me
203.0.113.25
```
Distinta: `192.168.1.37` es una dirección **privada** (no existe en internet). El router de tu red reescribe el origen de tus paquetes con su IP pública: eso es **NAT**. Lo montarás en el ejercicio 07.

**4.**
```console
$ sudo ss -tlnp | grep -E '0\.0\.0\.0|\[::\]'
LISTEN 0  128  0.0.0.0:22  0.0.0.0:*  users:(("sshd",pid=1234,fd=3))
```
Un servidor SSH expuesto tiene sentido si entras a la máquina desde otra; si no, debería escuchar solo en `127.0.0.1` o estar apagado. Cada puerto abierto a la red es superficie de ataque.
