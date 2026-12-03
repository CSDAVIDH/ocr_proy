# Clientes y órdenes de servicio

Todas las rutas requieren un access token:

```http
Authorization: Bearer <accessToken>
```

El taller se toma del JWT cuya membresía activa fue verificada por
`JwtAuthGuard`. No envíes `workshopId`: los DTOs rechazan campos desconocidos.
Un identificador de otro taller responde `404` para no revelar su existencia.

## Clientes

Base: `/api/v1/clients`

- `POST /`: crea cliente. Campos: `name` (requerido), `phone`, `email`,
  `document`, `address`, `notes`. El documento se normaliza a mayúsculas y no
  puede repetirse en el mismo taller. Responde `201`.
- `GET /`: lista clientes paginados. Query: `page` (1), `pageSize` (20, máximo
  100), `q` (busca nombre, teléfono o documento) y `status` (`active`,
  `inactive` o `all`; por defecto `active`).
- `GET /:id`: consulta un cliente activo del taller.
- `PATCH /:id`: edita sus campos; los campos opcionales pueden enviarse como
  `null` para limpiar valores opcionales.
- `DELETE /:id`: marca `deletedAt`, sin borrar físicamente el cliente.

Ejemplo de creación:

```http
POST /api/v1/clients
Content-Type: application/json
Authorization: Bearer <accessToken>
```

```json
{
  "name": "María Silva",
  "phone": "+55 11 99999-0000",
  "email": "maria@example.com",
  "document": "123.456.789-00",
  "address": "Rua das Flores 10",
  "notes": "Prefiere contacto por la tarde"
}
```

## Órdenes

Base: `/api/v1/service-orders`

- `POST /`: crea una orden y sus líneas en una transacción. Requiere `clientId`,
  `orderNumber` y al menos un item con `model`, `quantity` y `unitPrice`.
- `GET /`: lista órdenes activas del taller; acepta `page`, `pageSize`, `q`
  (número de orden o nombre, teléfono y documento del cliente), `clientId`,
  `paymentStatus` (`PENDING`/`PAID`), `startDate` y `endDate` (fechas ISO;
  una fecha `YYYY-MM-DD` en `endDate` incluye el día completo).
- `GET /:id`: consulta orden, cliente e items.
- `PATCH /:id`: edita cliente, número, fecha, notas y/o reemplaza todos los
  items. La nueva lista, si se envía, debe contener de 1 a 100 items.
- `PATCH /:id/payment`: cambia `paymentStatus`; al marcar `PAID` se asigna
  `paidAt`, al volver a `PENDING` se limpia.
- `DELETE /:id`: marca `deletedAt` sin borrar físicamente la orden.

Ejemplo de creación (las cantidades y precios deben ser cadenas decimales;
el cliente no envía subtotales):

```http
POST /api/v1/service-orders
Content-Type: application/json
Authorization: Bearer <accessToken>
```

```json
{
  "clientId": "UUID-del-cliente-del-taller",
  "orderNumber": "OS-2026-001",
  "orderDate": "2026-11-08T12:00:00.000Z",
  "notes": "Entrega acordada para el viernes",
  "items": [
    { "model": "Vestido", "quantity": "2.500", "unitPrice": "10.20" },
    { "model": "Ajuste de manga", "quantity": "1", "unitPrice": "3.15" }
  ]
}
```

Los subtotales de línea y orden se calculan con Prisma Decimal y redondeo
`HALF_UP` a dos decimales. Cantidades deben ser positivas y tener como máximo
tres decimales; precio unitario debe ser no negativo y tener hasta dos.
PostgreSQL también exige que el cliente, la orden, sus items y sus miembros
pertenezcan al mismo taller mediante claves foráneas compuestas.

Ejemplo de cambio de pago:

```http
PATCH /api/v1/service-orders/UUID-de-la-orden/payment
Content-Type: application/json
Authorization: Bearer <accessToken>
```

```json
{ "paymentStatus": "PAID" }
```

## Errores esperados

- `400`: DTO inválido, decimal inválido, fecha invertida o campo no permitido.
- `401`: token ausente, inválido o membresía inactiva.
- `404`: recurso inexistente, eliminado o perteneciente a otro taller.
- `409`: documento de cliente o número de orden duplicado dentro del taller.

Para solicitudes listas para usar, ver [clients-orders.http](./clients-orders.http).
