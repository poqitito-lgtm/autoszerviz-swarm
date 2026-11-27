# Autószerviz Időpontfoglaló – Docker Swarm Projekt

## 1. Az alkalmazás célja
Többkonténeres webalkalmazás autószerviz időpontok rögzítésére, lekérdezésére és törlésére. A rendszer demonstrálja a mikroszolgáltatás-alapú architektúrát, a Docker Swarm orchestrációt, a szolgáltatások skálázását, az automatikus hibajavítást (self-healing) és a perzisztens adattárolást.

## 2. Architektúra
A rendszer három elkülönített szolgáltatásból épül fel, amelyek egy titkosított overlay hálózaton (szerviz-net) kommunikálnak:

    [Felhasználó / Böngésző]
             │
             ▼  (HTTP :8080 / Cloudflare Tunnel)
    +-------------------------+
    |   frontend (Nginx)      |  <-- Csak ez a port publikált
    +-------------------------+
             │  (belső DNS: http://backend:5000)
             ▼
    +-------------------------+
    | backend (Python Flask)  |  <-- Állapotmentes, 2+ replika (Load Balanced)
    +-------------------------+
             │  (belső DNS: db:5432, Docker Secret)
             ▼
    +-------------------------+
    |    db (PostgreSQL)      |  <-- Tartós tárolás (db_data volume)
    +-------------------------+

* **Frontend (frontend):** nginx:1.27.0-alpine alapú egyedi image (poqitito/autoszerviz-frontend:1.1). Kiszolgálja a statikus HTML/JS felületet és reverse proxyként továbbítja az /api kéréseket.
* **Backend (backend):** python:3.11.9-slim alapú egyedi Flask REST API Gunicorn szerverrel (poqitito/autoszerviz-backend:1.0). Állapotmentes, vízszintesen skálázható.
* **Adatbázis (db):** postgres:16.3-alpine relációs adatbázis, amely névvel ellátott Docker volume-ban tárolja az adatokat, jelszavát pedig Docker Secretből olvassa.

## 3. Előfeltételek
* Docker Engine (Swarm mód engedélyezve)
* Docker Hub fiók
* cloudflared kliens a nyilvános eléréshez

## 4. Build és Deploy lépések

1. Repository klónozása és belépés a mappába:
   git clone https://github.com/poqitito-lgtm/autoszerviz-swarm.git
   cd autoszerviz-swarm

2. Swarm inicializálása és adatbázis jelszó (Secret) létrehozása:
   docker swarm init
   echo "NagyonTitkosSzervizJelszo2026" | docker secret create db_password -

3. Stack telepítése:
   docker stack deploy -c stack.yml autoszerviz
   docker stack services autoszerviz

4. Nyilvános elérés indítása:
   cloudflared tunnel --url http://localhost:8080

## 5. Tesztelési eredmények
* **Funkcionális teszt:** Új időpont felvétele és sikeres visszaolvasása a táblázatban.
* **Skálázás:** docker service scale autoszerviz_backend=3 paranccsal a backend replikák száma 3-ra növelve, a kérések elosztása működik.
* **Hibatűrés:** Egy futó backend konténer docker kill paranccsal történő leállítása után a Swarm automatikusan új példányt indított.
* **Perzisztencia:** A db szolgáltatás kényszerített újraindítása (docker service update --force autoszerviz_db) után a korábban rögzített foglalások hiánytalanul megmaradtak.
* **Külső elérés:** A publikus TryCloudflare URL mobilinternetről tesztelve és elérhető.

## 6. Nyilvános URL és ismert korlátozások
* **Aktuális publikus URL:** https://growing-impaired-admitted-arbitration.trycloudflare.com
* **Korlátozások:** A TryCloudflare Quick Tunnel ideiglenes URL-t biztosít, amely csak a bemutató és a helyi gép futása alatt aktív. Egyetlen Swarm manager node használata esetén a node-szintű kiesés nem tolerálható, kizárólag a konténerszintű hibatűrés demonstrálható.
