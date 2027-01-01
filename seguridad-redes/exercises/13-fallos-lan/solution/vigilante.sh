#!/bin/sh
# Vigilante de la LAN (reto 3): avisa si contesta más de una MAC por la puerta de enlace o hay más de un servidor DHCP.
# Uso, en pc1:  sh /root/vigilante.sh   (con cron o un bucle, cada pocos minutos)
macs=$(arping -c2 -I eth0 10.10.1.254 | grep -o '\[[0-9A-F:]*\]' | sort -u)
dhcp=$(nmap --script broadcast-dhcp-discover 2>/dev/null | grep 'Server Identifier' | tr -d ' |' | sort -u)
[ "$(echo "$macs" | grep -c .)" -le 1 ] || echo "AVISO: varias MAC contestan por 10.10.1.254:" $macs
[ "$(echo "$dhcp" | grep -c .)" -le 1 ] || echo "AVISO: varios servidores DHCP en la LAN:" $dhcp
echo "revisado: $(echo "$macs" | grep -c .) MAC por la puerta de enlace, $(echo "$dhcp" | grep -c .) servidor(es) DHCP"
