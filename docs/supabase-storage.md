# Documentos privados en Supabase Storage

## Configuración de Supabase

1. En Supabase, crea el bucket `service-order-documents` y marca **Private**.
2. No habilites acceso público ni políticas de lectura anónima. La API accede
   al bucket con su clave de servidor y verifica la membresía/taller antes de
   cada operación.
3. En `backend/api/.env`, configura `SUPABASE_URL` y
   `SUPABASE_SERVICE_ROLE_KEY` con los valores del proyecto. La service role key
   es solo del backend: nunca se copia a Flutter, Postman compartido, Git o
   variables públicas del frontend.
4. Ajusta opcionalmente `DOCUMENT_MAX_FILE_SIZE_BYTES` (1 a 10.485.760) y
   `DOCUMENT_SIGNED_URL_TTL_SECONDS` (60 a 3.600; predeterminado 300).

El archivo `backend/api/.env.example` contiene los nombres y valores vacíos.
No se necesitan credenciales para compilar ni ejecutar las pruebas unitarias:
el módulo devuelve `503` si se intenta una operación real de Storage sin
configuración. No es necesario instalar Supabase localmente. PostgreSQL local
continúa ejecutándose con Docker.

## Contrato de la API

Todas las rutas requieren `Authorization: Bearer <accessToken>`. El taller se
obtiene del JWT; no se acepta `workshopId` enviado por el cliente.

### Subir un archivo

`POST /api/v1/service-orders/{orderId}/documents`

Enviar `multipart/form-data` con un único campo `file`. Formatos admitidos:
JPG/JPEG, PNG, WEBP y PDF. La extensión, el MIME type y la firma del contenido
se validan en el backend. El límite predeterminado es 10 MiB.

Respuesta: metadatos del documento, tamaño en bytes como cadena y checksum
SHA-256. El contenido binario se guarda en Storage, nunca en PostgreSQL.

### Listar metadatos

`GET /api/v1/service-orders/{orderId}/documents`

Solo lista documentos activos de una orden activa del taller autenticado. No
devuelve la clave interna de Storage ni un enlace permanente.

### Descargar

`GET /api/v1/documents/{id}/download`

Devuelve `url`, `expiresIn` y `expiresAt`. El enlace firmado es temporal y
apunta al bucket privado. El cliente debe abrirlo antes del vencimiento.

### Eliminar

`DELETE /api/v1/documents/{id}`

Primero elimina el objeto en Storage y luego establece `deletedAt` en los
metadatos. Si falla Storage, la API conserva el registro activo para reintentar.
Si falla el guardado de metadatos tras una subida, la API intenta eliminar el
objeto recién subido y registra un error sanitizado si la compensación también
falla.

## Pruebas

`npm test` ejecuta las pruebas HTTP/mock existentes y las pruebas de documentos
con Storage simulado, sin llamar a Supabase ni requerir secretos. `npm run
test:db` prueba las restricciones tenant contra PostgreSQL local. La prueba
manual de Supabase real requiere configurar las dos variables protegidas en el
`.env` local y usar un usuario/orden de prueba.

Los objetos siguen la ruta generada por el backend:
`workshops/{workshopId}/orders/{orderId}/{documentId}.{extension}`. El cliente no
puede controlar esa ruta.
