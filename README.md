# Sistema de gestión de órdenes de servicio de confección

Monorepo para la aplicación móvil Flutter y la API NestJS.

## Estructura

- `mobile/app_flutter/`: aplicación móvil Flutter.
- `backend/api/`: API REST NestJS con TypeScript.
- `docs/`: documentación y decisiones técnicas.

## Requisitos

- Docker Engine o Docker Desktop con Docker Compose.
- Node.js y npm para ejecutar la API.
- Flutter stable para la aplicación móvil. Android requiere Android Studio y el
  Android SDK; compilar o ejecutar iOS requiere macOS y Xcode.

## PostgreSQL local

Desde la raíz del proyecto, prepara la configuración local y valida Compose
antes de iniciar el servicio:

```sh
cp -n .env.example .env
docker compose config
docker compose up -d
docker compose ps
```

Compose lee la configuración de `.env`; el ejemplo contiene credenciales
ficticias solo para desarrollo. El puerto `5432` queda expuesto únicamente en
`localhost` y los datos persisten en el volumen `postgres_data`.

Para consultar los logs:

```sh
docker compose logs postgres
```

Para detener PostgreSQL y conservar el contenedor y los datos:

```sh
docker compose stop postgres
```

Para detener y retirar los contenedores y la red, pero conservar los datos:

```sh
docker compose down
```

No uses `docker compose down -v` si quieres conservar la base.

## Conexión desde NestJS

La API carga sus variables desde `backend/api/.env`. Copia el ejemplo si aún no
tienes ese archivo y genera un secreto local para JWT:

```sh
cd backend/api
npm install
cp -n .env.example .env
if grep -q '^JWT_ACCESS_SECRET=$' .env; then
  sed -i "s|^JWT_ACCESS_SECRET=$|JWT_ACCESS_SECRET=$(openssl rand -base64 48)|" .env
fi
npm run prisma:migrate:deploy
npm run start:dev
```

Si ya existe `backend/api/.env`, conserva sus secretos y comprueba que
`DATABASE_URL` y `DIRECT_URL` apunten a `confeccion_db` en `localhost:5432`.
Ambas URLs de ejemplo están preparadas para Prisma.

Consulta [docs/backend-development.md](docs/backend-development.md) para más
detalles del entorno local. El alcance y el contrato de los endpoints de sesión
están descritos en [docs/authentication.md](docs/authentication.md).

## Clientes y órdenes de servicio

La API implementa clientes y órdenes multi-tenant, con aislamiento por el taller
del JWT, borrado lógico, paginación y totales monetarios calculados con Decimal.
Consulta [docs/clients-orders.md](docs/clients-orders.md) para el contrato y
[docs/clients-orders.http](docs/clients-orders.http) para ejemplos de solicitudes.

## Documentos de órdenes

La API permite adjuntar archivos a una orden y guardar únicamente sus
metadatos en PostgreSQL. Supabase Storage requiere un bucket privado y
credenciales configuradas en `backend/api/.env`; nunca expongas la service role
key al cliente. Consulta [docs/supabase-storage.md](docs/supabase-storage.md)
para configurar el bucket, variables de entorno, endpoints y pruebas.

## Aplicación móvil y OCR

La demo Flutter de OCR está en `mobile/app_flutter/` y solo apunta a Android e
iOS. El motor local de Google ML Kit, la interpretación de órdenes y las
instrucciones de instalación y pruebas están descritos en
[docs/ocr-mobile.md](docs/ocr-mobile.md). La compilación iOS requiere macOS y
Xcode. La arquitectura de autenticación móvil y la configuración de la API se
describen en [docs/flutter-authentication.md](docs/flutter-authentication.md).
