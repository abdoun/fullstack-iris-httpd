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

## Access

| URL | Description |
| --- | --- |
| <http://localhost:8087/> | Redirects to `/lunch-order/` |
| <http://localhost:8087/lunch-order/> | Angular Lunch Order application |
| <http://localhost:8087/api/lunchorder/test> | REST smoke test (`Hello, Test!`) |
| <http://localhost:9092/csp/sys/UtilHome.csp> | IRIS Management Portal (also reachable through port 8087) |

### IRIS login

- Username: `SuperUser`
- Password: `SYS`

IRIS requires a password change at first login.

### REST API

The gateway maps `/api/lunchorder` to the IRIS web application registered by the startup script. Routes are defined in `Iris/cls/OrdersRestApi.cls`:

```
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

## Configuration notes

- **Persistent data:** `/home/durable` on the host is mounted at `/durable` in the Iris container. It must be writable by UID/GID `51773` (`irisowner`). On a fresh host, run `docker run --rm -v /home/durable:/durable alpine chown -R 51773:51773 /durable` once.
- **CSP gateway:** `Webserver/csp/CSP.ini` points at `iris:1972` (the Docker network name and internal SuperServer port), not at a physical host.
- **Angular routing:** `Webserver/html/lunch-order/.htaccess` is the SPA fallback. Apache enables `AllowOverride` only for `/lunch-order` and redirects the site root with `RedirectMatch 301 ^/$ /lunch-order/`.
- **TLS:** `Webserver/conf/httpd-ssl.conf` uses `@SECLEVEL=0` because the bundled certificate key is 1024-bit. Replace the certificate with a 2048-bit one and remove that flag for production.
- **Security:** REST calls are unauthenticated via `UnknownUser` + `LunchOrderRole`. This is intended for a local exercise. Use real authentication and least-privilege roles before exposing the service.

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
- If `http://localhost:8087/api/lunchorder/test` returns 403, check that `UnknownUser` has `LunchOrderRole`.
