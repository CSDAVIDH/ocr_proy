# Autenticación de la API

## Configuración

Define `JWT_ACCESS_SECRET` en `backend/api/.env` con al menos 32 bytes
aleatorios. Puedes generar un valor local con `openssl rand -base64 48`. No
incluyas secretos reales en el repositorio ni los compartas.

Las contraseñas se almacenan con Argon2id. Los access tokens JWT duran 15
minutos y los refresh tokens opacos duran 30 días. PostgreSQL almacena solo el
hash SHA-256 del refresh token. Cada renovación revoca el anterior y emite uno
nuevo. Logout revoca el refresh token presentado.

## Endpoints

Base: `http://localhost:3000/api/v1/auth`

### Registrar un usuario y su taller

`POST /register` crea el usuario, el taller, la membresía `OWNER` y la sesión
en una transacción. El correo se normaliza a minúsculas. Se rechazan campos no
declarados, incluido `workshopId`.

```http
POST /api/v1/auth/register
Content-Type: application/json
```

```json
{
  "name": "Ana Costura",
  "email": "ANA@example.com",
  "password": "UnaClaveSegura2026!",
  "workshopName": "Taller Ana"
}
```

La respuesta `201` contiene `accessToken`, `refreshToken`, `tokenType`,
`expiresIn` y el usuario con el taller creado. El correo debe ser válido; la
contraseña debe tener entre 12 y 128 caracteres.

### Iniciar sesión

`POST /login` acepta credenciales y, opcionalmente, un `workshopId` para escoger
el taller activo. Si se envía, el servidor solo lo acepta cuando el usuario
tiene una membresía activa en ese taller. Sin selección explícita se usa la
membresía activa más antigua. La respuesta incluye el taller activo en
`user.workshop` y todas las membresías autorizadas en `user.workshops`.

```http
POST /api/v1/auth/login
Content-Type: application/json
```

```json
{
  "email": "ana@example.com",
  "password": "UnaClaveSegura2026!",
  "workshopId": "UUID-de-un-taller-autorizado"
}
```

`workshopId` es opcional. Correo, contraseña incorrecta y taller no autorizado
producen una respuesta genérica `401`.

### Renovar sesión

`POST /refresh` rota el refresh token. El token anterior no puede reutilizarse.

```http
POST /api/v1/auth/refresh
Content-Type: application/json
```

```json
{
  "refreshToken": "token-recibido-al-iniciar-sesion"
}
```

### Cerrar sesión

`POST /logout` revoca el refresh token actual y responde `204 No Content`.

```http
POST /api/v1/auth/logout
Content-Type: application/json
```

```json
{
  "refreshToken": "refresh-token-vigente"
}
```

### Consultar el contexto autenticado

`GET /me` requiere `Authorization: Bearer <accessToken>`. El taller se obtiene
del token firmado y se vuelve a validar contra la membresía activa; no se toma
un `workshopId` enviado por Flutter como autoridad.

```http
GET /api/v1/auth/me
Authorization: Bearer <accessToken>
```

El guard rechaza tokens inválidos, miembros inactivos y cambios de rol. Para
operar en otro taller autorizado, inicia sesión seleccionando el identificador
de ese taller y usa el access token correspondiente. Un taller ajeno se
rechaza.

## Pruebas

Desde `backend/api/`, ejecuta:

```sh
npm test
```

Las pruebas HTTP usan un proveedor Prisma en memoria y cubren registro,
duplicados, login, contraseña incorrecta, rutas protegidas, talleres
independientes, selección/rechazo de taller, renovación, replay y logout. Para
verificar restricciones PostgreSQL reales, ejecuta `npm run test:db:isolated`
desde `backend/api/` usando la base local dedicada `confeccion_db_test` (ver
[postgresql-prisma.md](postgresql-prisma.md)).
