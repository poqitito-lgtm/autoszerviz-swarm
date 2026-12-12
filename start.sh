#!/bin/bash
set -e

cd "$(dirname "$0")"

export DOCKER_HOST=unix:///var/run/docker.sock

IP=$(hostname -I | awk '{print $1}')

if [ "$(docker info --format '{{.Swarm.LocalNodeState}}')" != "active" ]; then
    echo "Swarm inicializálása ezen az IP-n: $IP"
    docker swarm init --advertise-addr "$IP"
else
    echo "A Docker Swarm már aktív."
fi

if ! docker secret ls --format '{{.Name}}' | grep -q "^db_password$"; then
    echo "Adatbázis secret létrehozása..."
    echo "NagyonTitkosSzervizJelszo2026" | docker secret create db_password -
else
    echo "A db_password secret már létezik."
fi

echo "Stack telepítése..."
docker stack deploy --detach=true -c stack.yml autoszerviz

echo "Várakozás a szolgáltatások indulására..."
while true; do
    NOT_READY=$(docker stack services autoszerviz --format '{{.Replicas}}' | grep -vE '^([1-9][0-9]*)/\1$' || true)
    if [ -z "$NOT_READY" ]; then
        break
    fi
    sleep 2
done

echo "Minden szolgáltatás elindult!"
docker stack services autoszerviz

echo "OK: Helyi elérés: http://${IP}:8080 (vagy http://localhost:8080)"
