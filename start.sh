#!/usr/bin/env bash
set -e

cd ~/autoszerviz-swarm
export DOCKER_HOST=unix:///var/run/docker.sock

# 1. Swarm inicializálása csak akkor, ha még nem aktív
if [ "$(docker info --format '{{.Swarm.LocalNodeState}}')" != "active" ]; then
    WSL_IP=$(hostname -I | awk '{print $1}')
    echo "Swarm inicializálása ezen az IP-n: $WSL_IP"
    docker swarm init --advertise-addr "$WSL_IP"
else
    echo "A Docker Swarm már aktív."
fi

# 2. Secret létrehozása csak akkor, ha még nem létezik
if ! docker secret inspect db_password >/dev/null 2>&1; then
    echo "Adatbázis secret létrehozása..."
    echo "NagyonTitkosSzervizJelszo2026" | docker secret create db_password -
else
    echo "A db_password secret már létezik."
fi

# 3. Alkalmazás stack telepítése / frissítése
echo "Stack telepítése..."
docker stack deploy --detach=true -c stack.yml autoszerviz

# 4. Várakozás, amíg minden szolgáltatás eléri a kívánt replikaszámot
echo "Várakozás a szolgáltatások indulására..."
for i in {1..30}; do
    NOT_READY=$(docker stack services autoszerviz --format "{{.Replicas}}" | awk -F'/' '$1 != $2 {print $0}')
    if [ -z "$NOT_READY" ]; then
        echo "Minden szolgáltatás elindult!"
        break
    fi
    sleep 2
done

# 5. Állapot és HTTP-válasz ellenőrzése
docker stack services autoszerviz
echo ""
if curl -s -o /dev/null -w "%{http_code}" http://localhost:8080 | grep -q "200"; then
    echo "OK: Az alkalmazás elérhető a http://localhost:8080 címen."
else
    echo "FIGYELEM: A frontend még indul, ellenőrizd pár másodperc múlva: curl -I http://localhost:8080"
fi
