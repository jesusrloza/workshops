#!/usr/bin/env bash
# Solución del reto 15: luis administra desde la sede 2. Sobre la base  bash scripts/escenario.sh 14
# Uso (desde seguridad-redes/):  bash exercises/15-reto-sede2/solution/reto.sh
set -euo pipefail
cd "$(dirname "$0")/../../.."
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }
d=exercises/15-reto-sede2/solution

# 1. Firewall de router2: desde internet solo el túnel, y solo con router; la oficina solo hace ping a la sede 2
podman cp $d/router2.nft rl-router2:/etc/router2.nft
en router2 nft -f /etc/router2.nft

# 2. La sede 2 navega por la central: el DNS y el proxy del router, a través del túnel
en pc4 sh -c 'echo nameserver 10.10.1.254 > /etc/resolv.conf'
en router sed -i 's|^acl oficina src 10.10.0.0/16$|acl oficina src 10.10.0.0/16 10.20.0.0/16|' /etc/squid/oficina.conf
en router squid -k reconfigure -f /etc/squid/oficina.conf

# 3. SSH de luis: la clave nace en pc4 y solo su parte pública viaja a srv; pc4, y solo pc4, entra en @admins
en pc4 sh -c 'mkdir -p -m 700 /root/.ssh && ssh-keygen -q -t ed25519 -N "" -C luis@pc4 -f /root/.ssh/id_ed25519'
en srv sh -c "adduser -D -s /bin/sh luis && echo 'luis:*' | chpasswd -e >/dev/null && install -d -o luis -g luis -m 700 /home/luis/.ssh"
en pc4 cat /root/.ssh/id_ed25519.pub | podman exec -i rl-srv sh -c 'cat > /home/luis/.ssh/authorized_keys && chown luis:luis /home/luis/.ssh/authorized_keys && chmod 600 /home/luis/.ssh/authorized_keys'
en srv sed -i 's/^AllowUsers ana$/AllowUsers ana luis/' /etc/ssh/sshd_config.d/10-oficina.conf
en srv sh -c 'sshd -t && kill -HUP $(cat /run/sshd.pid)'
en router nft add element inet filtro admins '{ 10.20.1.10 }'
en pc4 sh -c 'ssh-keyscan -t ed25519 srv.oficina.lab >> /root/.ssh/known_hosts 2>/dev/null'   # a mano: compara la huella con la de srv

# 4. El panel: certificado de cliente de luis (la clave, en pc4; la firma, en pc2) y su línea en el map de nginx
en pc4 openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /root/luis.key -out /root/luis.csr -subj "/O=Oficina Lab/CN=luis" 2>/dev/null
en pc4 cat /root/luis.csr | podman exec -i rl-pc2 sh -c 'cat > /root/ca/luis.csr'
podman cp exercises/07-tls-pki/solution/cliente.ext rl-pc2:/root/ca/cliente.ext
en pc2 openssl x509 -req -in /root/ca/luis.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days 30 -extfile /root/ca/cliente.ext -out /root/ca/luis.crt 2>/dev/null
en pc2 cat /root/ca/luis.crt | podman exec -i rl-pc4 sh -c 'cat > /root/luis.crt'
en pc2 cat /root/ca/ca.crt | podman exec -i rl-pc4 sh -c 'cat > /root/ca.crt && cat /root/ca.crt >> /etc/ssl/certs/ca-certificates.crt'
en srv sed -i 's/^\t"~^SUCCESS:CN=ana,"  1;$/&\n\t"~^SUCCESS:CN=luis," 1;/' /etc/nginx/http.d/oficina.conf
en srv nginx -t 2>/dev/null
en srv nginx -s reload

# 5. Detección: el firewall corta el SSH de quien no administra; Suricata deja constancia del intento
en router sh -c "printf '%s\n' '' '# 5. SSH a srv desde un equipo de la LAN que no administra (el firewall lo corta; aquí queda el aviso)' 'alert tcp [10.10.1.0/24,!10.10.1.10] any -> 10.10.2.10 22 (msg:\"OFICINA SSH a srv desde un equipo que no administra\"; flow:to_server; flags:S,12; classtype:attempted-admin; sid:1000010; rev:1;)' >> /etc/suricata/oficina.rules"
en router suricatasc -c reload-rules >/dev/null
echo "✔ reto 15 aplicado"
