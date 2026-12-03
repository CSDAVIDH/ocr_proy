# PostgreSQL local con Docker y Prisma 6

## Conexiones

Desde la raíz del repositorio, inicia la base local:

```sh
docker compose up -d postgres
```

El contenedor crea la base `confeccion_db` y el usuario configurado, escucha
solo en `localhost:5432` y conserva sus datos en el volumen `postgres_data`.
La contraseña incluida en `compose.yaml` es exclusivamente para desarrollo
local; no la reutilices en otro entorno.

Copia `backend/api/.env.example` como `backend/api/.env`. Sus valores locales
configuran `DATABASE_URL` para Prisma Client y `DIRECT_URL` para Prisma Migrate.
No guardes `.env` en Git.

Para usar Supabase en lugar de Docker, reemplaza ambos valores por las
conexiones de tu proyecto: usa una conexión directa en `DIRECT_URL` para
migraciones; `DATABASE_URL` puede usar el pooler si el entorno lo requiere.
Conserva los parámetros SSL que indique Supabase y no compartas credenciales.

## Comandos de desarrollo

Desde `backend/api/`:

```sh
npm install
npm run prisma:format
npm run prisma:validate
npm run prisma:migrate:dev -- --name nombre_del_cambio
npm run prisma:generate
```

`migrate dev` requiere una base de desarrollo accesible y una shadow database.
El historial incluye la migración base, el alcance de los refresh tokens,
creador/auditoría, tipo de documento y clientes/órdenes. Los cambios de nombres
`orderedAt` a `orderDate`, `description` a `notes`/`model` y `lineTotal` a
`subtotal` se aplican mediante renombres SQL para preservar datos. La migración
de clientes también agrega documento único por taller, dirección y borrado
lógico; órdenes conservan auditoría de creador y agregan miembro actualizador.

## Despliegue

En producción, configura `DATABASE_URL` y `DIRECT_URL` como variables protegidas
del entorno de despliegue y ejecuta `npm run prisma:migrate:deploy` durante el
despliegue. No ejecutes `migrate dev` en producción. Después construye y ejecuta
la API con `npm run build` y `npm run start:prod`.

## Aislamiento por taller

`Client` tiene clave única `(id, workshopId)` y `ServiceOrder` exige que
`(clientId, workshopId)` apunte a esa pareja. La orden también referencia al
miembro creador mediante `(workshopId, createdById)`. `OrderItem` y `OrderDocument`
referencian `(serviceOrderId, workshopId)`; por tanto la base rechaza una orden,
línea o documento asociados a otro taller. `AuditLog` asocia al actor usando la
pareja `(workshopId, userId)` de `WorkshopMember`, y exige un actor no nulo.

Los campos `@@unique([id, workshopId])` de `Client` y `ServiceOrder` son
necesarios como destinos de esas claves foráneas compuestas, aunque `id` ya sea
clave primaria.

Las claves foráneas protegen la consistencia de los datos, pero la autorización
de cada petición debe comprobar en el backend que el usuario autenticado tiene
una membresía activa para el taller y el rol requerido. `workshopId` debe venir
del contexto autenticado/validado por el servidor, no ser confiado desde Flutter.

`OrderDocument` guarda `storageKey`, metadatos, checksum opcional y borrado
lógico; los binarios viven fuera de PostgreSQL en el bucket privado
`service-order-documents`. La FK compuesta conserva el aislamiento entre taller
y orden. `OrderDocument.documentType` limita el tipo a `IMAGE` o `PDF`; la
migración clasifica los registros previos por MIME type y se detiene ante tipos
desconocidos en vez de asignarles una categoría a ciegas. Consulta
[supabase-storage.md](supabase-storage.md) para la configuración del proveedor.

`ServiceOrder.subtotal` y `OrderItem.subtotal` son `Decimal`. `OrderPricingService`
calcula los importes en NestJS con Prisma Decimal a partir de cantidades y
precios en cadenas decimales; el cliente no envía subtotales. El servicio valida
escalas `NUMERIC(12,3)`/`NUMERIC(12,2)` y aplica redondeo `HALF_UP` a las líneas.
Clientes y órdenes usan borrado lógico y consultas filtradas por el taller del
JWT.

## Pruebas de integridad en base aislada

La prueba `backend/api/test/database-constraints.integration.cjs` debe ejecutarse
**exclusivamente** contra una base de datos local dedicada: `confeccion_db_test`.
El script usa **solo** `DATABASE_URL_TEST` y `DIRECT_URL_TEST` (no `DATABASE_URL`/
`DIRECT_URL`) y rechaza la ejecución si faltan, si apuntan a un host no local
(`localhost`, `127.0.0.1` o `::1`), si usan pgbouncer/pooler, si la base no es
exactamente `confeccion_db_test`, si no apuntan a la misma base/host, o si las
variables de desarrollo apuntan a la base de pruebas.

### Preparación (una vez)

1. Verifica que PostgreSQL sea el contenedor del proyecto y esté disponible:
   `docker compose ps` y `docker compose port postgres 5432` (debe corresponder a
   `127.0.0.1:5432` del servicio del proyecto).
2. Crea `backend/api/.env.test.local` (excluido de Git, sin sobrescribir `.env`)
   con `DATABASE_URL_TEST` y `DIRECT_URL_TEST` apuntando a `confeccion_db_test`
   en PostgreSQL local (misma credencial/host local de desarrollo, distinta base).
   No agregues conexiones remotas, Supabase, Render ni poolers.
3. Crea la base de pruebas (sin eliminar ni sobrescribir bases existentes):
   `docker compose exec -T postgres psql -U <POSTGRES_USER> -d postgres -c "CREATE DATABASE confeccion_db_test;"`
   Si ya existe, inspecciona su estado y no la recrees.
4. Aplica migraciones existentes únicamente a la base de pruebas:
   `cd backend/api && npm run prisma:migrate:deploy:test`
   (el script mapea `DATABASE_URL_TEST`/`DIRECT_URL_TEST` a las variables que
   Prisma CLI requiere, sin modificar `.env` de desarrollo).

### Verificación de aislamiento

- Confirma que `.env.test.local` define `DATABASE_URL_TEST`/`DIRECT_URL_TEST`
  hacia `confeccion_db_test` (host local) y que `backend/api/.env` y `.env` raíz
  siguen apuntando a `confeccion_db`.
- Ejecuta la prueba solo después de esta confirmación; el script imprime la
  base/host objetivo y se detiene antes de conectar si la configuración no es segura.
- Puedes listar bases sin exponer credenciales:
  `docker compose exec -T postgres psql -U <POSTGRES_USER> -d postgres -tAc "SELECT datname FROM pg_database ORDER BY 1;"`

### Ejecución y uso futuro

- Ejecutar prueba de integridad aislada: `cd backend/api && npm run test:db:isolated`
- Para ejecuciones futuras, reutiliza `confeccion_db_test` y vuelve a aplicar
  migraciones solo si hay cambios pendientes (`npm run prisma:migrate:deploy:test`).
- La base `confeccion_db` de desarrollo no debe modificarse por este flujo. El
  script no usa `TRUNCATE`, no ejecuta `prisma migrate reset`, no ejecuta
  `docker compose down -v` y solo elimina los registros sintéticos que crea.
