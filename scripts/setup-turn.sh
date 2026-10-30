#!/usr/bin/env bash
# TURN-Server (coturn) für Videoanrufe im Handy einrichten: vermittelt das Live-Bild, wenn zwei Spieler
# wegen ihrer Router keine direkte Verbindung bekommen.
#   sudo ./scripts/setup-turn.sh            (öffentliche IP wird ermittelt)
#   sudo TURN_IP=1.2.3.4 ./scripts/setup-turn.sh
#
# Was passiert:
#   1. coturn installieren, /etc/turnserver.conf schreiben (alte Datei wird gesichert)
#      - Anmeldung nur mit zeitlich begrenzten Zugangsdaten (use-auth-secret), die ds_handy pro Anruf erzeugt
#      - keine Weiterleitung in private Netze (Schutz des Servers), Kontingente gegen Missbrauch
#   2. Firewall (ufw, falls aktiv): 3478 TCP/UDP und 49160–49200 UDP
#   3. Zwei Zeilen ans Ende von server-data/secrets.cfg anhängen (ds_handy:turn_url, ds_handy:turn_secret)
# Das Geheimnis wird nicht angezeigt. Erneut ausführen ist gefahrlos: neues Geheimnis, die neuen Zeilen gelten
# (spätere "set"-Zeilen in secrets.cfg überschreiben frühere). Danach den FiveM-Server neu starten.
source "$(dirname "$0")/lib.sh"

[[ $EUID -eq 0 ]] || die "Bitte mit sudo ausführen."
SECRETS="$SERVER_DATA/secrets.cfg"
[[ -f "$SECRETS" ]] || die "$SECRETS fehlt – erst die Server-Einrichtung abschließen."

ip="${TURN_IP:-}"
if [[ -z "$ip" ]]; then
  ip="$(curl -fsS --max-time 5 https://api.ipify.org || true)"
  [[ -n "$ip" ]] || ip="$(hostname -I | awk '{print $1}')"
fi
[[ "$ip" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Öffentliche IP nicht erkannt. Bitte so starten: sudo TURN_IP=<IP> $0"
info "Öffentliche IP: $ip"

info "1/3 coturn installieren und einrichten"
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq coturn >/dev/null
geheim="$(openssl rand -hex 32)"
[[ -f /etc/turnserver.conf ]] && cp /etc/turnserver.conf "/etc/turnserver.conf.bak.$(date +%Y%m%d%H%M%S)"
umask 077
cat > /etc/turnserver.conf <<EOF
# Geschrieben von scripts/setup-turn.sh (Videoanrufe ds_handy)
listening-port=3478
external-ip=$ip
min-port=49160
max-port=49200
fingerprint
use-auth-secret
static-auth-secret=$geheim
realm=aurelia-life
total-quota=60
user-quota=4
max-bps=1500000
stale-nonce=600
no-cli
no-multicast-peers
no-tls
no-dtls
log-file=syslog
# keine Weiterleitung ins eigene Netz bzw. auf den Server selbst
denied-peer-ip=0.0.0.0-0.255.255.255
denied-peer-ip=10.0.0.0-10.255.255.255
denied-peer-ip=100.64.0.0-100.127.255.255
denied-peer-ip=127.0.0.0-127.255.255.255
denied-peer-ip=169.254.0.0-169.254.255.255
denied-peer-ip=172.16.0.0-172.31.255.255
denied-peer-ip=192.168.0.0-192.168.255.255
denied-peer-ip=::1
EOF
chown root:turnserver /etc/turnserver.conf 2>/dev/null || true
chmod 640 /etc/turnserver.conf
[[ -f /etc/default/coturn ]] && sed -i 's/^#\?TURNSERVER_ENABLED=.*/TURNSERVER_ENABLED=1/' /etc/default/coturn
systemctl enable coturn >/dev/null 2>&1 || true
systemctl restart coturn
systemctl is-active --quiet coturn || die "coturn startet nicht – Details: journalctl -u coturn -n 50"

info "2/3 Firewall"
if command -v ufw >/dev/null 2>&1 && ufw status | grep -q '^Status: active'; then
  ufw allow 3478/udp >/dev/null
  ufw allow 3478/tcp >/dev/null
  ufw allow 49160:49200/udp >/dev/null
  info "ufw: 3478 TCP/UDP und 49160–49200 UDP freigegeben"
else
  warn "ufw nicht aktiv – Ports ggf. selbst freigeben."
fi
warn "Beim Hoster (Firewall im Kundenmenü) ebenfalls freigeben: 3478 TCP/UDP, 49160–49200 UDP."

info "3/3 Zugang für ds_handy in secrets.cfg eintragen (angehängt, nicht angezeigt)"
{
  echo ""
  echo "# TURN für Videoanrufe (scripts/setup-turn.sh, $(date +%Y-%m-%d))"
  echo "set ds_handy:turn_url \"turn:$ip:3478?transport=udp,turn:$ip:3478?transport=tcp\""
  echo "set ds_handy:turn_secret \"$geheim\""
} >> "$SECRETS"
unset geheim

info "Fertig. Jetzt den FiveM-Server neu starten, dann gelten die neuen Werte."
