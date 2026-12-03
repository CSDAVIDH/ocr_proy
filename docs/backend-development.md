# Desarrollo local del backend

## PostgreSQL local con Docker

Requisitos: Docker Engine o Docker Desktop con Docker Compose. Desde la raíz
del monorepo, crea la configuración local y valida Compose antes de iniciar
contenedores:

```sh
cp -n .env.example .env
docker compose config
docker compose up -d
docker compose ps
docker compose logs postgres
```

El servicio usa la imagen oficial `postgres:16-alpine`, publica el puerto
`5432` solo en `localhost` y espera a que el healthcheck indique disponibilidad.
Comprueba que `docker compose ps` muestre `healthy`; si no, revisa los logs y no
continúes con la API hasta resolver el error.

La base nueva se llama `confeccion_db`. El usuario y la contraseña se definen en
el `.env` raíz mediante `POSTGRES_USER` y `POSTGRES_PASSWORD`. Los valores de
`.env.example` son ficticios y solo sirven para desarrollo local.

El volumen nombrado `postgres_data` conserva la información de PostgreSQL.
Las variables `POSTGRES_*` de la imagen inicializan un volumen vacío; cambiar
esas variables no altera usuarios ni bases ya existentes en un volumen usado.
No elimines el volumen para resolver diferencias de configuración.

Para detener el servicio y conservar los datos:

```sh
docker compose stop postgres
```

Para volver a iniciarlo, ejecuta `docker compose start postgres`. También puedes
retirar los contenedores y la red, manteniendo el volumen:

```sh
docker compose down
```

No ejecutes `docker compose down -v` si quieres conservar los datos.

## Conexión desde NestJS

La API carga sus variables desde `backend/api/.env`. Desde esa carpeta:

```sh
cd backend/api
npm install
cp -n .env.example .env
```

Configura un secreto JWT local de al menos 32 bytes en `JWT_ACCESS_SECRET`
(por ejemplo, con `openssl rand -base64 48`). No sobrescribas un `.env` ya
existente; revisa que `DATABASE_URL` y `DIRECT_URL` tengan el mismo usuario y
contraseña que el `.env` raíz y apunten a `confeccion_db` en
`localhost:5432`. Ambos archivos `.env` están excluidos por el `.gitignore`
raíz.

Aplica las migraciones y levanta el backend:

```sh
npm run prisma:migrate:deploy
npm run start:dev
```

La API comprueba NestJS y ejecuta una consulta sencilla a PostgreSQL en
`GET http://localhost:3000/api/v1/health`. Devuelve `503 Service Unavailable`
si la base no responde. La ruta anterior `/api/health` se conserva como alias.
Los endpoints de sesión están bajo `/api/v1/auth`: `POST /register`,
`POST /login`, `POST /refresh`, `POST /logout` y la ruta protegida `GET /me`.

La prueba HTTP de humo usa un proveedor Prisma en memoria:

```sh
npm run test:smoke
```

### Prueba de restricciones PostgreSQL (base aislada)

La prueba de integridad real debe ejecutarse solo contra la base local dedicada
`confeccion_db_test`, nunca contra `confeccion_db` ni contra entornos remotos.

```sh
cd backend/api
npm run prisma:migrate:deploy:test   # aplica migraciones existentes solo en confeccion_db_test
npm run test:db:isolated             # ejecuta database-constraints.integration.cjs con .env.test.local
```

Requisitos previos: PostgreSQL del proyecto disponible en `localhost:5432`,
archivo `backend/api/.env.test.local` (excluido de Git, sin sobrescribir `.env`)
con `DATABASE_URL_TEST`/`DIRECT_URL_TEST` apuntando a `confeccion_db_test`, y
base `confeccion_db_test` creada en el contenedor del proyecto. El script usa
exclusivamente esas variables de prueba, valida host/base/aislamiento (rechaza
remotos y poolers) y se detiene si no es seguro. Consulta
[postgresql-prisma.md](postgresql-prisma.md) para la preparación, verificación de
aislamiento y uso futuro.

## Archivos de órdenes

El módulo de documentos almacena binarios en Supabase Storage y metadatos en
PostgreSQL. Copia las variables `SUPABASE_URL` y
`SUPABASE_SERVICE_ROLE_KEY` desde `backend/api/.env.example` a tu `.env` local
solo cuando vayas a probar Storage real. El bucket debe ser privado;
`DOCUMENT_MAX_FILE_SIZE_BYTES` controla el máximo admitido (hasta 10 MiB) y
`DOCUMENT_SIGNED_URL_TTL_SECONDS` controla los enlaces temporales. Las pruebas
automatizadas usan mocks y no requieren credenciales. Consulta
[supabase-storage.md](supabase-storage.md) para los pasos y el contrato HTTP.
