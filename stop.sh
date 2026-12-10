#!/usr/bin/env bash
set -e

export DOCKER_HOST=unix:///var/run/docker.sock

# 1. Alkalmazás stack eltávolítása, ha fut
if docker stack ls --format "{{.Name}}" | grep -qx "autoszerviz"; then
    echo "Az autoszerviz stack leállítása..."
    docker stack rm autoszerviz

    echo "Várakozás a konténerek és a hálózat leállására..."
    while docker network inspect autoszerviz_szerviz-net >/dev/null 2>&1; do
        sleep 2
    done
    echo "Stack és hálózat sikeresen eltávolítva."
else
    echo "Az autoszerviz stack nem fut."
fi

# 2. Adatbázis secret törlése, ha létezik
if docker secret inspect db_password >/dev/null 2>&1; then
    echo "Adatbázis secret törlése..."
    docker secret rm db_password
else
    echo "A db_password secret nem létezik."
fi

# 3. Swarm mód kikapcsolása, ha aktív
if [ "$(docker info --format '{{.Swarm.LocalNodeState}}')" = "active" ]; then
    echo "Kilépés a Docker Swarm módból..."
    docker swarm leave --force
else
    echo "A Docker Swarm mód nem aktív."
fi

echo "Minden folyamat tisztán leállt."


# 4. Opcionális teljes adattörlés (--clean kapcsolóval)
if [ "$1" = "--clean" ]; then
    docker volume rm autoszerviz_db_data 2>/dev/null && echo "Adatbázis volume törölve." || echo "Nincs törölhető volume."
fi