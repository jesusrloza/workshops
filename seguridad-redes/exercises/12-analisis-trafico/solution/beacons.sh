#!/bin/sh
# Busca balizas (beaconing) en una captura: orígenes que abren conexiones a intervalos casi fijos.
# Uso (en el router): sh /tmp/beacons.sh /tmp/oficina.pcapng
tshark -r "$1" -Y 'tcp.flags.syn == 1 && tcp.flags.ack == 0' -T fields -e ip.src -e ip.dst -e tcp.dstport -e frame.time_relative 2>/dev/null |
awk '{ k = $1 " -> " $2 ":" $3
       if (k in ult) { d = $4 - ult[k]; n[k]++; s[k] += d; s2[k] += d * d }
       ult[k] = $4 }
     END { for (k in n) if (n[k] >= 4) {
             m = s[k] / n[k]; v = s2[k] / n[k] - m * m; if (v < 0) v = 0
             printf "%-34s %3d intervalos  media %5.1f s  desviación %4.1f s%s\n", k, n[k], m, sqrt(v), (sqrt(v) < 0.5 && m > 1) ? "  ← baliza" : "" } }' | sort
