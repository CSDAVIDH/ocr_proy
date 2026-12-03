# Autenticación Flutter

## Arquitectura

El cliente Flutter conserva la pantalla OCR existente y la muestra después de
validar la sesión. La autenticación se encuentra en `mobile/app_flutter/lib/auth/`:

- `ApiConfig` valida y centraliza el origen de la API.
- `AuthApiClient` configura Dio, el interceptor Bearer y la renovación single-flight.
- `SecureTokenStorage` adapta `flutter_secure_storage` a la interfaz `TokenStorage`.
- `AuthRepository` implementa el contrato HTTP de autenticación.
- `SessionController` restaura y mantiene el estado de sesión.
- `AuthGate` muestra carga, autenticación o la pantalla OCR según ese estado.
- `AuthenticationScreen` contiene los formularios de login y registro.

El MVP asume que cada usuario pertenece a un taller. El registro crea el taller
en el backend; Flutter no solicita ni envía `workshopId`.

## URL de la API

La URL se proporciona en tiempo de ejecución con `API_BASE_URL`. No se incluyen
URLs de producción ni secretos en el código:

```sh
# Android Emulator
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000

# iOS Simulator
flutter run --dart-define=API_BASE_URL=http://localhost:3000
```

En un dispositivo físico, utiliza la IP LAN del equipo que ejecuta NestJS y
permite conexiones desde la red local según la configuración de desarrollo del
servidor y del dispositivo. Para producción, configura el origen HTTPS:

```sh
flutter run --dart-define=API_BASE_URL=https://api.example.com
```

La aplicación rechaza una URL ausente o mal formada. HTTP solo se permite para
localhost, el emulador Android y direcciones IPv4 privadas. No pases tokens,
contraseñas ni otros secretos mediante `dart-define`.

## NestJS local

NestJS carga `backend/api/.env` y escucha en `PORT`, o en el puerto `3000` si no
se define. No copies ni sobrescribas un `.env` existente. Con PostgreSQL local
ya iniciado y el esquema ya preparado, arranca la API sin ejecutar migraciones:

```sh
cd backend/api
npm run start:dev
```

En otra terminal, comprueba la salud de la API:

```sh
curl -i http://localhost:3000/api/v1/health
```

La ruta de salud requiere que PostgreSQL responda. Un `503` apunta a un problema
de conexión con la base; no ejecutes migraciones para resolverlo sin revisar
primero el estado del entorno. `GET /api/v1/auth/me` sin credenciales debe
responder `401`.

Desde R3.3, NestJS habilita CORS para los orígenes web locales documentados y
permite configurar orígenes adicionales mediante `CORS_ORIGINS`. CORS no afecta
las peticiones Dio nativas de Android/iOS; sí es necesario para Flutter Web.

## Contrato de autenticación

La base de rutas es `/api/v1/auth`:

| Operación | Ruta | Solicitud |
| --- | --- | --- |
| Registro | `POST /register` | `name`, `email`, `password`, `workshopName` |
| Login | `POST /login` | `email`, `password` |
| Renovación | `POST /refresh` | `refreshToken` |
| Logout | `POST /logout` | `refreshToken` |
| Usuario actual | `GET /me` | `Authorization: Bearer <accessToken>` |

El registro valida una contraseña de 12 a 128 caracteres y el backend crea el
taller y la membresía OWNER. Login y registro devuelven los tokens junto al
usuario. La respuesta de `/me` contiene `userId`, `workshopId` y `role`.

## Peticiones y errores

Dio está centralizado en `AuthApiClient`, con límites de tiempo de conexión,
envío y recepción. El interceptor añade el access token como Bearer a rutas
protegidas. Las pantallas no realizan peticiones HTTP directamente.

Los errores de Dio se traducen a categorías de conexión, autorización, conflicto,
servidor o respuesta inesperada. La interfaz muestra mensajes comprensibles;
los tokens y las credenciales no se escriben en logs ni se muestran en pantalla.

## Almacenamiento y ciclo de sesión

`flutter_secure_storage` guarda access y refresh token en el almacenamiento
seguro de la plataforma. Los tokens no se guardan en SharedPreferences.
`TokenStorage` puede sustituirse por almacenamiento en memoria durante las
pruebas.

Al arrancar, `SessionController` lee las credenciales y consulta `/me`; la
presencia de tokens locales por sí sola no autentica al usuario. Si no existen,
se muestra login. Los errores temporales de red dejan los tokens intactos y
permiten volver a intentar la validación.

Ante un 401 protegido, el interceptor excluye login, registro, refresh y logout,
y comparte una única operación de renovación entre solicitudes simultáneas. Al
rotar, persiste ambos tokens y reintenta cada petición como máximo una vez. Si
una petición antigua recibe tarde un 401, compara el Bearer utilizado con el
token actual y reintenta con el token nuevo sin volver a consumir el refresh
token anterior. Un refresh rechazado o un segundo 401 invalida la sesión y
limpia las credenciales. Errores de red/servidor durante la renovación no
destruyen una sesión que aún puede recuperarse.

Logout envía el refresh token para solicitar revocación y limpia siempre las
credenciales locales, incluso si el servidor no está disponible. Si falla la
revocación, la interfaz informa que el cierre fue local.

## Pruebas y ejecución

Desde `mobile/app_flutter`:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Las pruebas de autenticación usan almacenamiento en memoria y adaptadores HTTP
simulados. No se conectan a producción, a PostgreSQL ni al backend real. La
construcción Android requiere Android SDK; para probar iOS se necesita macOS y
Xcode.

Para instalar y ejecutar en un emulador Android conectado:

```sh
flutter devices
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

El identificador del emulador puede variar; utiliza el que devuelve
`flutter devices`. En un Android físico, sustituye `10.0.2.2` por la IP LAN del
equipo NestJS y permite el tráfico local en el firewall. En iOS Simulator usa
`http://localhost:3000`. Para producción utiliza únicamente HTTPS.

### Lista de validación manual contra NestJS

Con la API y su base de desarrollo existentes disponibles, usa una cuenta nueva
identificada con un nombre y un taller de prueba, y un correo único. No reutilices
cuentas existentes. No guardes ni compartas la contraseña de prueba, tokens,
capturas que los contengan o registros HTTP con cuerpos de autenticación.

1. Registra la cuenta y comprueba que llega a la pantalla OCR; el backend crea
   automáticamente el taller y la membresía OWNER.
2. Cierra sesión, vuelve a iniciar con esa cuenta y comprueba que `/me` permite
   entrar a OCR.
3. Fuerza la detención y reapertura de la app; la sesión debe restaurarse con
   `/me`, no solo por la presencia de tokens locales.
4. Cierra sesión desde la barra de OCR; la app debe volver al formulario y el
   servidor debe revocar el refresh token.
5. Prueba una contraseña incorrecta y confirma que se presenta un error sin
   perder el formulario.
6. Con una sesión guardada, detén temporalmente NestJS y vuelve a abrir la app:
   debe ofrecer reintentar sin borrar credenciales. Reinicia NestJS y reintenta.
7. Espera la expiración real del access token (15 minutos según el backend),
   vuelve a consultar `/me` y verifica la rotación automática del refresh token.
8. No manipules el almacenamiento seguro ni reutilices credenciales existentes
   para probar un refresh revocado. Para comprobar un token inválido, usa solo
   un token sintético de prueba contra el endpoint de refresh.

### Validación R3.2 ejecutada

El 25 de noviembre de 2026 se comprobó que la API no respondía en
`localhost:3000`; no se inició NestJS ni se enviaron solicitudes de autenticación.
Los archivos de entorno locales estaban presentes y las comprobaciones
automatizadas confirmaron, sin imprimir valores, que el secreto JWT cumple el
mínimo del backend y que las dos URLs de base de datos apuntan a loopback. El
puerto local 5432 tenía un listener, pero no se pudo comprobar el estado de
PostgreSQL con `pg_isready` porque esa utilidad no está instalada.

El AVD `pixel7` estaba configurado. El APK debug compiló y se instaló, pero el
emulador perdió la conexión y terminó con código 139 durante el intento de abrir
la aplicación; `flutter run` llegó a iniciar el servicio Dart VM antes de perder
el dispositivo. No se completó una prueba de interfaz ni un flujo real de
login/registro/logout. No se creó ningún usuario y no se modificaron datos ni
migraciones.

La última validación automatizada registró `flutter analyze` limpio y 65 tests
aprobados, incluidos 35 tests aislados de autenticación. La integración real
sigue pendiente.

## R3.3 — Flutter Web Integration

### Recuperación tras el cierre de VS Code (25 de noviembre de 2026)

La carpeta de trabajo no contiene metadatos Git, por lo que no fue posible
consultar `git status` ni comparar un diff para atribuir con certeza cada
cambio anterior al cierre. No se revirtieron ni sobrescribieron archivos.

La evidencia disponible sitúa `backend/api/src/main.ts` y esta documentación
como actualizados a las 20:44; `build/web` ya existía desde las 20:46. La
configuración de API y el cliente de autenticación son anteriores. No se
encontraron archivos fuente `.tmp`, `.orig`, `.rej` o de swap; las copias `.bak`
de `.vscode` datan del 24 de noviembre y no se modificaron. Esto indica que la
configuración de CORS y la sección R3.3 ya estaban presentes antes de continuar,
pero, sin Git, no permite determinar quién las escribió ni si existieron otros
cambios parciales.

La revisión confirmó que ya estaban implementados `API_BASE_URL`, el cliente
Dio con interceptor Bearer y renovación single-flight, la exclusión de las
rutas de login/registro/refresh/logout, el almacenamiento de ambos tokens y
los flujos de registro, login, `/auth/me`, restauración y logout. No fue
necesario reconstruir el módulo ni cambiar código Dart/NestJS. La única
corrección de esta recuperación es la frase histórica sobre CORS que
contradecía la configuración R3.3 descrita más abajo.

Validaciones de esta recuperación:

- `flutter pub get` terminó correctamente y no cambió `pubspec.lock`.
- `flutter analyze` terminó sin incidencias y `flutter test` aprobó 65 tests.
- `flutter build web --dart-define=API_BASE_URL=http://localhost:3000`
  terminó correctamente. Flutter mostró una advertencia no fatal sobre la
  fuente de `CupertinoIcons`; el bundle web se generó.
- `npm run build` y `npm run test:auth` terminaron correctamente. Los dos
  tests de autenticación backend usan una implementación Prisma en memoria;
  no escribieron en PostgreSQL.
- Chrome cargó la aplicación desde `http://127.0.0.1:5000` y mostró el
  formulario de acceso. No se enviaron credenciales desde el navegador.
- La API real respondió `200` a `/api/v1/health` e informó PostgreSQL
  disponible. Los preflight `OPTIONS` para los dos orígenes locales
  documentados respondieron `204` con `Access-Control-Allow-Origin` exacto.
  `GET /api/v1/auth/me` sin token respondió `401` e incluyó CORS, como se
  espera; para un origen no permitido no se devolvió
  `Access-Control-Allow-Origin`.

No se ejecutaron registro/login/logout contra la base real: eso requeriría
crear una cuenta y escribir datos de prueba. Por tanto, la conectividad HTTP,
el preflight y la pantalla web están comprobados, pero el flujo completo de
autenticación de punta a punta en Chrome queda pendiente de una cuenta de
prueba autorizada.

### R3.3.1 — Diagnóstico de `net::ERR_FAILED` en registro

La reproducción de diagnóstico identificó como origen exacto de Chrome
`http://localhost:8080`, configurado en `.vscode/launch.json` para
`Flutter Web Server (puerto 8080)`. NestJS respondía al preflight con `204`,
pero no incluía `Access-Control-Allow-Origin` para ese origen: los valores
locales predeterminados solo cubrían los puertos 5000. Chrome bloqueaba el
POST y mostraba `net::ERR_FAILED`; no era un rechazo TCP ni un error HTTP de
la ruta de registro. La discrepancia de puerto era la causa CORS demostrada.

El cliente Dio configura `Content-Type: application/json` en `BaseOptions`.
El interceptor omite `Authorization` para `/auth/register` porque esa ruta
está excluida de autenticación; tampoco añade otros headers de aplicación.
Por ello, el preflight de registro requiere `content-type`, no
`authorization`. La ruta final se compone como
`/api/v1/auth` + `/register` = `/api/v1/auth/register`, sin prefijo duplicado.

La corrección mínima es permitir el origen loopback exacto
`http://localhost:8080` en los defaults de desarrollo de `main.ts`. No se
habilita `*`, credenciales ni HTTP remoto; la lista de puertos 5000 existente
se conserva. Una instalación con `CORS_ORIGINS` definido debe añadir también
el origen exacto que utiliza:

```sh
CORS_ORIGINS=http://localhost:5000,http://127.0.0.1:5000,http://localhost:8080 npm run start:dev
```

Prueba de preflight para el origen configurado en VS Code:

```sh
curl -i -X OPTIONS http://localhost:3000/api/v1/auth/register \
  -H 'Origin: http://localhost:8080' \
  -H 'Access-Control-Request-Method: POST' \
  -H 'Access-Control-Request-Headers: content-type'
```

Después de la corrección, se puede comprobar el POST desde Chrome sin crear
usuarios: usar un password deliberadamente inferior a 12 caracteres. CORS
debe permitir la petición y NestJS debe responder `400` por validación antes
de llamar al servicio de autenticación o escribir en PostgreSQL. Un ejemplo
de datos enteramente ficticios para `curl` (no incluye un password válido):

```sh
curl -i http://localhost:3000/api/v1/auth/register \
  -H 'Origin: http://localhost:8080' \
  -H 'Content-Type: application/json' \
  --data '{"name":"R3.3.1 Fake Diagnostic","email":"r331-diagnostic@example.invalid","password":"short","workshopName":"Dummy Workshop"}'
```

Una prueba de registro exitosa requiere un password válido y crea una cuenta.
No se ejecutó contra la base conectada. Este ejemplo usa datos ficticios y solo
debe enviarse contra una API de pruebas aislada/autorizada, nunca contra
producción ni contra una base con datos reales:

```sh
curl -i http://localhost:3000/api/v1/auth/register \
  -H 'Origin: http://localhost:8080' \
  -H 'Content-Type: application/json' \
  --data '{"name":"R3.3.1 Isolated Test","email":"r331-isolated-test@example.com","password":"R3-Only-Test-Password-123!","workshopName":"Dummy Workshop"}'
```

Antes del cambio, `OPTIONS` desde `http://localhost:8080` respondió `204`
sin `Access-Control-Allow-Origin`; el preflight equivalente desde
`http://localhost:5000` sí incluía el origen exacto. En Chrome, la consola
confirmó que el preflight fue bloqueado y la solicitud reportó `net::ERR_FAILED`.
El browser no emitió el POST, así que NestJS no recibió esa solicitud. No se
crearon usuarios ni se modificaron datos.

Después del cambio, el mismo preflight respondió `204` con
`Access-Control-Allow-Origin: http://localhost:8080`,
`Access-Control-Allow-Methods` incluyendo `POST` y `OPTIONS`, y
`Access-Control-Allow-Headers: Authorization,Content-Type`. Desde la página
real de Chrome en `http://localhost:8080`, se envió el POST al endpoint exacto
con `Content-Type: application/json` y el payload ficticio de la prueba
anterior. Chrome recibió `400 Bad Request` de NestJS con el error de validación
de password y la respuesta incluyó `Access-Control-Allow-Origin`. Este `400`
controlado demuestra que el preflight ya pasó y que el POST llegó al backend;
la validación DTO lo rechazó antes del servicio de autenticación, sin crear
usuario ni cambiar PostgreSQL. NestJS no tiene middleware de logging por
solicitud HTTP, por lo que la respuesta del controlador/pipeline de validación
es la evidencia de recepción.

Al comenzar esta recuperación no había proceso escuchando en el puerto 3000:
`curl /api/v1/health` falló con conexión rechazada. Tras iniciar NestJS, health
respondió `200` y PostgreSQL figuró disponible. Ese es un problema distinto de
CORS: con el backend detenido habría rechazo de conexión; con el backend
activo, el origen 8080 causaba el bloqueo CORS observado. No se detectó mixed
content (ambos orígenes eran HTTP local), proxy ni firewall bloqueando la
conexión.

### CORS en NestJS

El origen de la interfaz web y el de la API son distintos aunque ambos usen
`localhost`: el navegador incluye el puerto de Flutter en el encabezado
`Origin`. Las peticiones JSON y `Authorization` generan un preflight `OPTIONS`.
NestJS responde a ese preflight mediante CORS; no se cambian el prefijo `/api`
ni los endpoints.

El backend permite por defecto estos orígenes locales exactos:
`http://localhost:5000`, `http://127.0.0.1:5000` y
`http://localhost:8080`. También admite una lista explícita separada por comas
mediante `CORS_ORIGINS`. Cada entrada debe ser un origen exacto, sin ruta ni
parámetros; los orígenes HTTP se limitan a loopback y los orígenes remotos
deben usar HTTPS. CORS permite GET, POST, PATCH, PUT, DELETE y OPTIONS, además
de `Authorization` y `Content-Type`. No habilita credenciales ni usa
`origin: '*'`.

Si se cambia el puerto o se sirve la app desde otro dominio, configura el
origen exacto en `CORS_ORIGINS` y reinicia NestJS. En producción, define
explícitamente el origen HTTPS del frontend. No incluyas `*` ni habilites
credenciales si no existe un requisito que lo justifique.

### Ejecutar Flutter Web y NestJS

Terminal del backend, desde `backend/api`:

```sh
CORS_ORIGINS=http://localhost:5000,http://127.0.0.1:5000,http://localhost:8080 npm run start:dev
```

La variable es opcional para desarrollo local si se mantienen los valores
predeterminados del backend. La API sigue usando el puerto configurado o 3000.

Terminal Flutter, desde `mobile/app_flutter`:

```sh
flutter pub get
flutter run -d chrome --web-port=5000 --dart-define=API_BASE_URL=http://localhost:3000
```

`API_BASE_URL` es el origen de NestJS y no el origen del frontend. El puerto
5000 fijo hace que el origen del navegador coincida con la lista CORS local.
La configuración `Flutter Web Server (puerto 8080)` de VS Code también está
permitida por defecto; si `CORS_ORIGINS` se define explícitamente, incluye
`http://localhost:8080` cuando uses ese launch.
Para compilar la versión web:

```sh
flutter build web --dart-define=API_BASE_URL=http://localhost:3000
```

El servidor que publique `build/web` debe usar uno de los orígenes permitidos,
o añadirse explícitamente a `CORS_ORIGINS`.

### Almacenamiento seguro web

La dependencia bloqueada `flutter_secure_storage` 11.2.0 incluye y registra su
implementación web; no requiere opciones distintas para este entorno. Usa
WebCrypto y almacenamiento local del navegador, y solo funciona en HTTPS o
`localhost`. Android e iOS conservan sus implementaciones nativas sin cambios.

El almacenamiento web no ofrece el mismo límite de seguridad que Keychain o el
almacenamiento protegido de Android: el origen del navegador y cualquier XSS que
se ejecute en él pueden solicitar el uso de las credenciales. Mantén HTTPS en
producción, evita scripts de terceros no confiables y no trates el cifrado en
el navegador como protección frente a XSS. No se usa SharedPreferences ni se
mantienen tokens en variables globales.

### Verificación manual desde Chrome

Con el backend levantado y Flutter servido en el puerto fijo:

1. Confirma `http://localhost:3000/api/v1/health` devuelve estado `ok`.
2. En Chrome, prueba crear una cuenta de prueba nueva con correo único y
   verificar el acceso a la app después del registro.
3. Cierra sesión, vuelve a entrar y confirma que `/me` carga la sesión.
4. Recarga la pestaña y confirma que la sesión se restaura desde el
   almacenamiento web; luego prueba logout.
5. Revisa la pestaña Network: el preflight `OPTIONS` debe terminar correctamente
   y devolver `Access-Control-Allow-Origin` con el origen exacto de Flutter.
6. No copies contraseñas ni tokens a logs, capturas, documentación o reportes.

No se deben afirmar resultados de registro/login hasta completar estos pasos
contra el backend y la base de desarrollo previstos.

## Límites conocidos

- La integración de red real depende de que el backend local/desplegado esté
  accesible desde el dispositivo y de que firewall/red estén configurados
  correctamente para el destino elegido.
- La aplicación no incorpora selección de talleres ni gestión de múltiples
  talleres.
- El logout revoca en el servidor cuando la llamada llega correctamente; ante
  una interrupción de red, solo puede garantizarse el borrado local.

## R3.3.2 — Preparación para Android físico

### Diagnóstico de configuración (27 de noviembre de 2026)

Flutter detectó el teléfono `25078RA3EE` (`EA8LKZS8ORDMPVO7`) por ADB con
Android 15/API 35. La interfaz LAN activa de Fedora es `eno1`, con
`192.168.0.243/24` en el momento de la compilación. Esta IP es dinámica:
compruébala de nuevo antes de cada prueba y no la trates como una dirección
fija.

`ApiConfig.fromEnvironment` lee `API_BASE_URL` mediante `String.fromEnvironment`
y admite HTTP para localhost, el emulador Android y direcciones IPv4 privadas
RFC1918. La IP `192.168.0.243` entra en esa regla. En un teléfono físico,
`localhost` se refiere al propio teléfono, no a Fedora; usa la IPv4 LAN del
equipo. No incluyas secretos en `--dart-define`.

El manifiesto principal solicita `INTERNET`. No declara permisos de cámara ni
de almacenamiento. `image_picker` no requiere configuración Android manual:
en Android 15 la galería usa el Photo Picker del sistema y la captura se delega
a la actividad de cámara del dispositivo. No se añadieron permisos de amplio
acceso a fotos ni `requestLegacyExternalStorage`. El APK fusionado también
contiene `ACCESS_NETWORK_STATE` y un permiso interno generado por AndroidX; no
son permisos manuales de cámara/galería.

El APK se compiló con `minSdk 24`, `targetSdk 36` y `compileSdk 36`. Cumple el
mínimo de `flutter_secure_storage` 11.2.0 y es compatible con el dispositivo
API 35. La app usa las opciones Android predeterminadas de ese plugin
(cifrado AES-GCM y envoltura de clave RSA-OAEP mediante Android Keystore); no
se modificó la configuración de almacenamiento seguro.

La excepción a cleartext está limitada a los manifiestos Android `debug` y
`profile` (`usesCleartextTraffic=true`), necesarios para la API de desarrollo
HTTP en la LAN. El APK `release` no recibe ese atributo desde el manifiesto
principal y mantiene el valor predeterminado seguro de Android para el target
actual: HTTP cleartext deshabilitado. Para producción, usa HTTPS.

### Cámara, galería e imagen/OCR

`DocumentImageService` solicita imágenes mediante `ImagePicker.pickImage` con
fuente cámara o galería. El resultado `XFile` se convierte a `File` usando su
ruta temporal local. La pantalla usa `Image.file` para previsualizar y
`image_cropper` para recortar. `OcrService` lee bytes desde ese archivo, aplica
preprocesamiento, guarda una copia JPEG temporal y llama a Google ML Kit con
`InputImage.fromFilePath`; el procesamiento OCR ocurre en Android. Los
paquetes ya declarados (`image_picker`, `image_cropper`,
`google_mlkit_text_recognition`, `image` y `path_provider`) cubren el flujo; no
se añadieron dependencias.

La selección/captura no se ejercitó en el teléfono en esta preparación. La
documentación de `image_picker` recomienda recuperar `retrieveLostData()` si
Android termina la actividad Flutter mientras la cámara/galería está abierta;
el flujo actual no implementa esa recuperación. Si el sistema mata el proceso
bajo presión de memoria, el resultado pendiente puede perderse. Es una mejora
puntual pendiente, no bloquea la prueba normal en primer plano.

El código de imágenes usa `dart:io File` e `Image.file`, que son apropiados para
el flujo Android actual. `XFile` ya se convierte a una ruta local; no se
requieren bytes para la previsualización ni OCR Android. No se cambió el
recorrido existente ni se eliminaron destinos Flutter Web; el OCR nativo ML
Kit sigue siendo un flujo móvil.

### Validaciones ejecutadas

- `flutter pub get`: correcto. `pubspec.yaml` y `pubspec.lock` no se cambiaron;
  no se actualizaron dependencias.
- `flutter analyze`: sin incidencias.
- `flutter test`: 65 tests aprobados.
- `flutter build apk --debug --dart-define=API_BASE_URL=http://192.168.0.243:3000`:
  correcto. APK generado en
  `mobile/app_flutter/build/app/outputs/flutter-apk/app-debug.apk` (231 MB).
- Se inspeccionó el manifiesto empaquetado: incluye `INTERNET`,
  `usesCleartextTraffic=true` en debug, no solicita permisos `CAMERA`,
  `READ_MEDIA_*` ni `READ_EXTERNAL_STORAGE`; muestra `minSdk 24`,
  `targetSdk 36` y `compileSdk 36`.
- `flutter devices` y ADB detectaron el teléfono físico modelo `25078RA3EE`,
  Android 15/API 35.
- No había proceso escuchando en el puerto 3000. No se hicieron peticiones
  reales desde el teléfono, no se instaló ni abrió el APK y no se realizaron
  pruebas de cámara, galería u OCR. La conectividad física depende de iniciar
  NestJS, permitir TCP/3000 solo en la red local confiable y que ambos equipos
  estén en la misma LAN.

No se modificaron archivos de NestJS, PostgreSQL, Prisma ni del esquema; no se
ejecutaron migraciones ni se alteraron datos.

### Ejecutar las pruebas en el teléfono

1. Conecta Fedora y el teléfono a la misma red Wi-Fi/LAN; confirma que ADB lo
   detecta:

   ```sh
   adb devices -l
   ```

2. Comprueba la IPv4 actual de Fedora. Sustituye la dirección en los siguientes
   comandos si cambió:

   ```sh
   ip -4 -o addr show scope global
   ```

3. Inicia el backend existente desde `backend/api`:

   ```sh
   npm run start:dev
   ```

   No ejecutes migraciones. Desde otra terminal, verifica conectividad por la
   interfaz LAN:

   ```sh
   curl -i http://192.168.0.243:3000/api/v1/health
   ```

   Debe responder `200`. Si falla desde el teléfono aunque funcione en Fedora,
   comprueba que NestJS escucha en una interfaz LAN y permite el puerto TCP
   3000 solo desde la red de confianza; no publiques la API en Internet.

4. Ejecuta e instala el APK debug directamente en el dispositivo:

   ```sh
   cd mobile/app_flutter
   flutter run -d EA8LKZS8ORDMPVO7 --dart-define=API_BASE_URL=http://192.168.0.243:3000
   ```

   El `--dart-define` debe contener la IP LAN del equipo Fedora, nunca
   `localhost`. El permiso HTTP solo está habilitado para build debug/profile.

5. Prueba los flujos manualmente:
   - Registra una cuenta de prueba nueva solo si tienes autorización para crear
     datos en la base de desarrollo; usa un correo único.
   - Cierra sesión, vuelve a entrar, fuerza el cierre de la app y ábrela para
     comprobar restauración de sesión.
   - En OCR, pulsa **Fotografiar**, acepta el uso de la app de cámara del
     sistema y confirma que la vista previa aparece.
   - Pulsa **Galería**, elige una imagen y confirma que la vista previa carga.
   - Recorta una imagen, ejecuta OCR y espera el resultado de ML Kit.
   - Edita campos detectados, cambia valores y confirma que las ediciones se
     reflejan en la revisión.
   - No captures documentos ni datos personales reales para estas pruebas.

Para probar cámara, galería, recorte y OCR, inicia sesión con una cuenta de
prueba autorizada. Si no existe una cuenta disponible, el flujo real de OCR
requiere autorización para crear una en la base de desarrollo; no se creó
ninguna durante esta preparación.
