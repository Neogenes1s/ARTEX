#!/bin/sh
# ArtexLab: Netz für Ziel-Apps in der VM (läuft als root über artexlab-ziele.service, vor Docker).
# - Dummy-Karte ziel0 mit 10.99.0.10: nur dort veröffentlichen Ziele ihre Ports (nicht am Draht, nicht an lab0)
# - Ziele (Docker-Netze 10.98.0.0/16) dürfen keine Verbindung selbst aufbauen: weder nach aussen, noch zum Host,
#   noch zu VM-Diensten. Antworten auf eingehende Verbindungen bleiben erlaubt.
# - Auf 10.99.0.0/24 sind nur die Ziel-Ports 8080-8099 offen (docker-proxy nimmt sie über INPUT an);
#   VM-Dienste wie SSH (22) oder LLMNR (5355) sind dort gesperrt.
set -eu
ip link show ziel0 >/dev/null 2>&1 || ip link add ziel0 type dummy
ip addr replace 10.99.0.10/32 dev ziel0
ip link set ziel0 up

weg() { while iptables -D "$@" 2>/dev/null; do :; done; }
iptables -N DOCKER-USER 2>/dev/null || true
weg DOCKER-USER -s 10.98.0.0/16 -m conntrack --ctstate NEW -j DROP
iptables -I DOCKER-USER -s 10.98.0.0/16 -m conntrack --ctstate NEW -j DROP

# INPUT jedes Mal in fester Reihenfolge neu setzen (oben nach unten: Ziel-Absender sperren, Ziel-Ports erlauben,
# Rest auf 10.99 sperren). -I 1 setzt nach oben, darum in umgekehrter Reihenfolge einfügen.
weg INPUT -s 10.98.0.0/16 -j DROP
weg INPUT -s 10.98.0.0/16 -m conntrack --ctstate NEW -j DROP
weg INPUT -d 10.99.0.0/24 -j DROP
weg INPUT -d 10.99.0.0/24 -p tcp --dport 8080:8099 -j ACCEPT
iptables -I INPUT 1 -d 10.99.0.0/24 -j DROP
iptables -I INPUT 1 -d 10.99.0.0/24 -p tcp --dport 8080:8099 -j ACCEPT
iptables -I INPUT 1 -s 10.98.0.0/16 -m conntrack --ctstate NEW -j DROP
