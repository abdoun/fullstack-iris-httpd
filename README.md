# fullstack-iris-httpd

InterSystems IRIS with a separate Apache HTTP Server (Web Gateway / CSP) serving an Angular "Lunch Order" application.

## Architecture

```
Browser
   |
   | http://localhost:8087/  -> 301 -> /lunch-order/
   | http://localhost:8087/api/lunchorder/...  (CSP gateway)
   v
Webserver container (Apache httpd + CSP gateway)
   |  CSP.ini -> iris:1972
   v
Iris container (InterSystems IRIS Community 2026.3)
   - Namespace: USER
   - Data: /durable (bind mount from /home/durable on the host)
```

### Services

| Service | Image | Host ports | Purpose |
| --- | --- | --- | --- |
| `iris` | `containers.intersystems.com/intersystems/iris-community:2026.3` | `9091 -> 1972`, `9092 -> 52773` | IRIS database, SuperServer and Management Portal |
| `webserver` | built from `Webserver/Dockerfile` (`httpd` + CSP gateway binaries copied from the IRIS image) | `8087 -> 80`, `8443 -> 443` | Apache serving the Angular app and proxying REST calls to IRIS |

## Requirements

The IRIS image used here (2026.3) requires the **x86-64-v3** CPU level: `AVX`, `AVX2`, `BMI1`, and `BMI2`. That means Intel Haswell / AMD Excavator or newer. The CSP gateway module loaded by Apache comes from the same IRIS image, so an unsupported CPU also kills the Webserver with `SIGILL` (exit 132).

Check the host before starting:

```bash
for f in avx avx2 bmi1 bmi2; do
  grep -qw "$f" /proc/cpuinfo && echo "$f: yes" || echo "$f: no"
done
```

There is no software workaround: a VM cannot expose instructions the physical CPU lacks. Older IRIS versions (2024.1–2025.2) still require `AVX` + `BMI`; versions before 2024.1 are end-of-life and their Community Edition licenses have expired. For a host that fails this check, use a supported machine or cloud VM and pull the current Community Edition image. The host also needs at least 2 CPUs for the `cpuset: "0-1"` setting.

Community Edition images include a free built-in license valid for about one year after the product version's release, so no license key is needed for a current tag. A free 35-day evaluation key can be requested from the InterSystems WRC/Evaluation Portal; commercial licenses are quote-based through InterSystems sales.

## Quick start

```bash
# from the repository root
docker compose up -d          # on hosts without the Compose plugin: docker-compose up -d
```

That single command:

1. Builds both images (`pull_policy: build` forces a rebuild on every `up`).
2. Starts IRIS, pinned to 2 CPUs (`cpuset: "0-1"`) to stay within the Community Edition core limit.
3. Runs `Iris/scripts/init.sh` automatically after IRIS starts (`iris-main --after`). The script:
   - imports and compiles every `.cls` file in `Iris/cls/` into the `USER` namespace;
   - creates/updates the REST web application `/api/lunchorder` with dispatch class `User.OrdersRestApi`;
   - creates the role `LunchOrderRole` and assigns it to `UnknownUser` so unauthenticated REST calls work;
   - prints progress to `docker compose logs iris`.

Stop with:

```bash
docker compose down
```

## Adding or changing IRIS classes

Put the `.cls` files in:

```
Iris/cls/
```

Example files already included:

- `Meals.cls`
- `Orders.cls`
- `OrdersRestApi.cls` (REST dispatch class)
- `Persons.cls`

They declare classes in the `User` package (for example `Class User.Meals ...`), which matches the `USER` namespace. The dispatch class is detected automatically by reading the `Class` line of `OrdersRestApi.cls`, so packages are supported. Re-run `docker compose up -d` after changing any class.

## Updating the Angular app

The static app under `Webserver/html/lunch-order/` is built from the sibling `../lunchorder` repository (Angular 10). After changing that source, rebuild with Node 14 and copy the output here:

```bash
ANGULAR="$(cd .. && pwd)/lunchorder"

docker run --rm -v "$ANGULAR:/app" -w /app node:14 npm ci
docker run --rm -v "$ANGULAR:/app" -w /app node:14 \
  npm run build -- --prod --base-href /lunch-order/

find Webserver/html/lunch-order -maxdepth 1 -type f ! -name '.htaccess' -delete
cp -a "$ANGULAR/dist/lunch-order/." Webserver/html/lunch-order/
docker compose up -d --build webserver
```

The app uses a relative API base (`/api/lunchorder`) and stores the JWT in `localStorage`. Unauthenticated users are redirected to `/lunch-order/login`.

## Access

| URL | Description |
| --- | --- |
| <http://localhost:8087/> | Redirects to `/lunch-order/` |
| <http://localhost:8087/lunch-order/> | Angular Lunch Order application (redirects to `/login` when signed out) |
| <http://localhost:8087/api/lunchorder/test> | REST smoke test (`Hello, Test!`) |
| <http://localhost:9092/csp/sys/UtilHome.csp> | IRIS Management Portal (also reachable through port 8087) |

### IRIS login

- Username: `SuperUser`
- Password: `SYS`

IRIS requires a password change at first login.

### REST API

The gateway maps `/api/lunchorder` to the IRIS web application registered by the startup script. Routes are defined in `Iris/cls/OrdersRestApi.cls`:

```
POST   /api/lunchorder/login          (public, returns a JWT)
GET    /api/lunchorder/test
GET    /api/lunchorder/meals          GET    /api/lunchorder/meal/:id
POST   /api/lunchorder/newmeal        PUT    /api/lunchorder/meal/:id
DELETE /api/lunchorder/meal/:id
GET    /api/lunchorder/persons        GET    /api/lunchorder/person/:id
POST   /api/lunchorder/newperson      PUT    /api/lunchorder/person/:id
DELETE /api/lunchorder/person/:id
GET    /api/lunchorder/orders         GET    /api/lunchorder/order/:id
POST   /api/lunchorder/neworder       PUT    /api/lunchorder/order/:id
DELETE /api/lunchorder/order/:id
```

All routes except `/login` require `Authorization: Bearer <token>`. The default app user (`abd` / `123`) is created by the startup script; tokens expire after one hour. The signing secret comes from the `JWT_SECRET` environment variable in `docker-compose.yml`.

### curl examples

Base URL:

```bash
API=http://localhost:8087/api/lunchorder
```

Login and store the token:

```bash
TOKEN=$(curl -sS -H 'Content-Type: application/json' \
  -d '{"username":"abd","password":"123"}' \
  "$API/login" | python3 -c 'import json,sys;print(json.load(sys.stdin)["token"])')
AUTH="Authorization: Bearer $TOKEN"
```

Smoke test:

```bash
curl -sS -H "$AUTH" "$API/test"
# Hello, Test!
```

Create data:

```bash
curl -sS -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"Name":"Alice Demo","Username":"alice","Password":"alice123"}' \
  "$API/newperson"

curl -sS -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"MealNo":1,"Name":"Pizza Margherita","Price":9.5}' \
  "$API/newmeal"

# Person and Meal are the numeric IDs returned by the calls above / by the list endpoints
curl -sS -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"Date":"2026-11-26","Person":9,"Meal":1,"MealSize":1,"MealPrice":9.5,"MealDressing":"none","PaidMethod":1}' \
  "$API/neworder"
```

Read data:

```bash
curl -sS -H "$AUTH" "$API/persons"
curl -sS -H "$AUTH" "$API/meals"
curl -sS -H "$AUTH" "$API/orders"
curl -sS -H "$AUTH" "$API/meal/1"
```

Update and delete:

```bash
curl -sS -X PUT -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"Name":"Alice Updated","Username":"alice","Password":"alice123"}' \
  "$API/person/9"

curl -sS -X DELETE -H "$AUTH" "$API/order/1"
```

Without a token these calls return `401`; with an expired or tampered token they also return `401`.

## Configuration notes

- **Persistent data:** `/home/durable` on the host is mounted at `/durable` in the Iris container. It must be writable by UID/GID `51773` (`irisowner`). On a fresh host, run `docker run --rm -v /home/durable:/durable alpine chown -R 51773:51773 /durable` once.
- **CSP gateway:** `Webserver/csp/CSP.ini` points at `iris:1972` (the Docker network name and internal SuperServer port), not at a physical host.
- **Angular routing:** `Webserver/html/lunch-order/.htaccess` is the SPA fallback. Apache enables `AllowOverride` only for `/lunch-order` and redirects the site root with `RedirectMatch 301 ^/$ /lunch-order/`.
- **TLS:** `Webserver/conf/httpd-ssl.conf` uses `@SECLEVEL=0` because the bundled certificate key is 1024-bit. Replace the certificate with a 2048-bit one and remove that flag for production.
- **Security:** `/login` is public and issues an HS256 JWT signed with `JWT_SECRET`. Every other REST route requires `Authorization: Bearer <token>`. Passwords in `SQLUser.Persons` are stored as PBKDF2-HMAC-SHA512 (random 16-byte salt, 100000 iterations); legacy plaintext/MD5 values are upgraded to that format on the next successful login. A signed-in user may edit or delete only their own person record and cannot change their username; creating new persons is admin-only. The `abd` account (`ADMINUSER` in `OrdersRestApi.cls`) may manage all records. Request handling still runs as `UnknownUser`, which has `LunchOrderRole` plus SQL grants on `SQLUser.Persons`, `Meals`, and `Orders`. This is intended for a local exercise; use real authentication and least-privilege roles before exposing the service.

## Repository layout

```
.
├── docker-compose.yml
├── Iris/
│   ├── Dockerfile
│   ├── cls/                 # put .cls files here
│   └── scripts/
│       ├── init.sh          # startup hook
│       └── init.isc.template
└── Webserver/
    ├── Dockerfile
    ├── conf/                # httpd.conf, httpd-ssl.conf
    ├── csp/                 # CSP.ini, CSP.log
    ├── html/                # root index.html and lunch-order Angular app
    └── ssl/                 # TLS certificates
```

## Troubleshooting

- Check automatic import: `docker compose logs iris | grep '>>>'`
- Verify classes: open the Management Portal → System Explorer → Classes, namespace `USER`.
- Verify the REST app: Management Portal → System Administration → Security → Applications → Web Applications → `/api/lunchorder`.
- If API calls return `401`, obtain a token from `/login` and send it as `Authorization: Bearer <token>`.
- If calls with a valid token return an empty list or `SQLCODE -99`, check that `UnknownUser` has `LunchOrderRole` and the SQL grants applied by `init.isc.template`.
