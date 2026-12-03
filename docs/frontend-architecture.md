# Auditoría de arquitectura frontend Flutter

> Estado actualizado por R7.1: preparación progresiva de `app/`, `core/` y
> `shared/`. Los módulos funcionales continúan pendientes de migración masiva.

## 1. Resumen ejecutivo

El frontend es una aplicación Flutter única y actualmente monolítica por carpetas.
Existe una implementación funcional de autenticación/JWT, OCR local y revisión
manual, mientras que Inicio, Clientes, Funcionarios y Perfil son demostraciones
en memoria o solamente visuales. No hay integración Flutter con las APIs reales
de clientes, órdenes ni documentos aunque el backend ya dispone de esos
contratos.

Estado global:

| Área | Estado | Evidencia principal |
|---|---|---|
| Autenticación API | Implementada y probada en unidad | Login, registro, `/auth/me`, refresh, logout e interceptor Dio |
| Gestión de sesión | Implementada | `ChangeNotifier` con restauración y estados de sesión |
| Navegación | Implementada de forma directa | `AuthGate`, `AppShell`, `NavigationBar` y `NavigationRail` |
| Captura OCR | Implementada en dispositivo | Cámara, galería, recorte y Google ML Kit |
| Interpretación/revisión OCR | Implementada en memoria | Reconstrucción, edición, cálculos `BigInt`, validaciones y confirmación local |
| Clientes | Demostrativa | Datos constantes, búsqueda local y formularios sin persistencia |
| Funcionarios | Demostrativa | Datos constantes, filtros y especialidades locales |
| Perfil | Demostrativa | Campos e imágenes locales sin persistencia |
| Órdenes de servicio | Parcial | Solo modelo OCR/revisión local; no llama a `/api/v1/service-orders` |

## 2. Tecnologías y dependencias

Aplicación ubicada en `mobile/app_flutter`.

- Flutter con Material 3 y Dart SDK `^3.12.0`.
- Dio `^5.11.1` para HTTP y interceptores.
- `flutter_secure_storage ^11.2.0` para access y refresh tokens.
- Google ML Kit Text Recognition `^0.17.1` para OCR en dispositivo.
- `image ^4.12.0` para orientación, brillo y contraste.
- `image_picker ^1.2.4`, `image_cropper ^13.0.0` y `path_provider ^2.1.6`.
- `ChangeNotifier`/`AnimatedBuilder` como gestor de estado ligero.
- Sin Provider, Riverpod, Bloc, GetX ni persistencia local declarada.
- Plataformas configuradas: Android, iOS y Web.

## 3. Estructura actual

```text
mobile/app_flutter/lib/
├── main.dart
├── auth/
│   ├── api_config.dart
│   ├── auth_gate.dart
│   ├── models/auth_models.dart
│   ├── network/
│   ├── repositories/
│   ├── session/
│   ├── screens/
│   └── storage/
├── models/
│   ├── cadastros_models.dart
│   └── ocr_models.dart
├── screens/
│   ├── app_shell.dart
│   ├── clientes_screen.dart
│   ├── cadastro_cliente_screen.dart
│   ├── detalhes_cliente_screen.dart
│   ├── funcionarios_screen.dart
│   ├── cadastro_funcionario_screen.dart
│   ├── detalhes_funcionario_screen.dart
│   ├── meu_perfil_screen.dart
│   ├── ocr_demo_screen.dart
│   └── order_review_screen.dart
├── services/
│   ├── document_image_service.dart
│   ├── image_preprocessor.dart
│   ├── ocr_service.dart
│   ├── ocr_reconstruction_service.dart
│   ├── order_interpreter.dart
│   └── order_review_service.dart
├── utils/brazilian_number_parser.dart
└── widgets/cadastro_widgets.dart
```

`test/` cubre autenticación, OCR, interpretación, revisión, preprocesamiento y
cadastros. La suite completa ejecutada en esta auditoría pasó satisfactoriamente.

## 4. Responsabilidad por área

### Autenticación

Estado terminado para la integración existente:

- `ApiConfig` lee y valida `API_BASE_URL`.
- `AuthApiClient` crea Dio, añade Bearer, renueva con un solo refresh compartido
  y expira la sesión ante refresh definitivo fallido.
- `AuthRepository` implementa login, registro, `/auth/me`, refresh y logout.
- `SecureTokenStorage` separa el acceso web/nativo detrás de `TokenStorage`.
- `SessionController` contiene restauración, login, registro, logout, reintento
  y expiración.
- `AuthGate` decide carga, autenticación o formulario.
- `AuthenticationScreen` contiene las formas de login y registro.

Protegidos y no sustituidos por esta reorganización: todos los componentes
anteriores, el interceptor, el almacenamiento seguro y el ciclo de sesión.

### Inicio

`AppShell` combina navegación y dashboard. En menos de 900 px usa
`NavigationBar`; desde 900 px usa `NavigationRail`. Las métricas y acciones
rápidas son datos locales o botones sin acción. No existe navegación nominal
centralizada ni rutas nombradas.

### OCR

El flujo está implementado localmente:

- Cámara y galería mediante `DocumentImageService`.
- Recorte opcional sin modificar la fotografía original.
- Preprocesamiento temporal y OCR con ML Kit.
- Interpretación flexible por etiquetas y geometría de tabla.
- Reconstrucción conservadora de facción, cliente, productos y totales.
- Revisión por pestañas, edición manual, observaciones, duplicado/adición/
  eliminación de productos y confirmación local.
- Validación de cantidades, precios, fechas y discrepancias.

La confirmación crea `ReviewedOrder` solo en memoria. No envía, guarda ni adjunta
nada al backend. La reconstrucción contiene casos específicos y candidatos de
OCR; debe conservarse como algoritmo protegido, no promocionarse a integración.

### Clientes

Existe interfaz completa para listar, buscar, crear, editar y ver detalles.
Los datos son dos objetos locales constantes. Los formularios validan CPF/CNPJ,
nombre y teléfono, pero no crean ni modifican registros persistentes ni llaman
a `/api/v1/clients`.

### Funcionarios

Existe interfaz completa de demostración: búsqueda, filtros, especialidades,
especialidad principal, vínculo y activo/inactivo. Los datos son constantes.
No existe API backend documentada para este módulo en el alcance consultado ni
integración Flutter.

### Perfil

Existe formulario para datos personales y del taller y selección local de foto
y logo. El email se presenta como solo lectura. No hay carga, actualización,
persistencia local ni integración con API.

### Órdenes de servicio

No hay un módulo listado/persistido separado. El único flujo es OCR + revisión
en memoria. Los contratos del backend existen para CRUD y documentos, pero
Flutter no contiene clientes HTTP, DTO, repositorios ni pantallas de lista/detalle
para órdenes.

## 5. Estado de implementación

### Terminado

- Configuración/uso real de autenticación y renovación JWT.
- Restauración de sesión y AuthGate.
- OCR local en Android/iOS.
- Interpretación, reconstrucción y cálculos del flujo OCR existente.
- Pruebas unitarias de autenticación y OCR/revisión.
- Navegación adaptativa móvil/desktop.

### Parcial

- Inicio: navegación presente, dashboard sin datos reales.
- Órdenes: generación/revisión presente; persistencia, listado y detalle ausentes.
- Clientes: UI presente; modelo/repository/API ausentes.
- Funcionarios: UI presente; modelo persistente/API ausentes.
- Perfil: UI presente; modelo persistente/API ausentes.

### Demostrativo o local

- Métricas de `AppShell`.
- Catálogos de clientes y funcionarios.
- Edición local de clientes y funcionarios.
- Perfil y imágenes.
- Acciones rápidas vacías.
- Confirmación OCR en memoria.

## 6. Dependencias y acoplamiento

Riesgos encontrados:

1. `AppShell` conoce directamente cada feature y también construye la pantalla
   de Inicio.
2. Pantallas usan `Navigator` + `MaterialPageRoute` internamente; no hay rutas
   centralizadas.
3. `OcrDemoScreen` contiene captura, estado, interpretación, navegación y widgets
   auxiliares. Es el mayor archivo con múltiples responsabilidades.
4. `OrderReviewScreen` concentra presentación, edición, cálculo delegado,
   validación, confirmación y diálogos.
5. `OcrReconstructionService` combina extracción general y datos específicos de
   un caso real. Debe preservarse su precisión sin extenderlo con dependencias UI.
6. Los registros locales `ClientRecord` y `EmployeeRecord` están en un modelo
   compartido y no representan contratos API.
7. `cadastro_widgets.dart` es realmente compartido; contiene secciones generales
   reutilizables y colores globales.
8. `ApiException`, configuración Dio y refresh están concentrados alrededor de
   autenticación, pero no existe todavía un cliente HTTP compartido para otros
   módulos.
9. No se encontró almacenamiento local persistente además de los tokens seguros.
10. No se encontró duplicación grave de servicios HTTP porque solo autenticación
   implementa API real.
11. No se encontró una dependencia circular establecida. Los acoplamientos actuales
   son principalmente navegación directa desde la pantalla hacia pantallas hijas.

## 7. Arquitectura propuesta

La migración debería conservar Dart sin paquetes de estado nuevos inicialmente.
Se propone una estructura por funcionalidades, con capas solo donde haya una
responsabilidad real:

```text
lib/
├── app/
│   ├── app.dart
│   └── router/
├── core/
│   ├── config/
│   ├── network/
│   ├── storage/
│   └── errors/
├── shared/
│   └── widgets/
└── features/
    ├── auth/
    ├── home/
    ├── ocr/
    ├── clients/
    ├── employees/
    ├── profile/
    └── service_orders/
```

Dentro de cada feature, usar únicamente:

- `presentation/` para widgets, pantallas y controladores ChangeNotifier.
- `domain/` solo cuando exista lógica independiente suficiente: entidades,
  contratos de repositorio y casos de uso.
- `data/` para modelos serializables, datasources y repositorios concretos.

No crear las tres capas vacías en features completamente demostrativas.

### División recomendada

| Feature | Separación recomendada |
|---|---|
| auth | Mantener en data/presentation y extraer una única fuente de sesión |
| home | Presentación y contratos opcionales hacia métricas |
| ocr | data para imágenes/ML Kit, domain para modelos OCR/intérprete/cálculos, presentation para captura/revisión |
| clients | data para DTO/API después de implementar, domain para entidad/repository, presentation para CRUD |
| employees | presentation/modelos locales primero; domain/data solo al existir API |
| profile | presentation más imagen local; domain/data al integrar backend/storage |
| service_orders | data/domain/presentation completos al integrar backend; OCR debe producir un DTO/entidad, no empujar directamente a una pantalla |

## 8. Responsabilidades por capas

### `app/`

- `MaterialApp`, tema, `AuthGate` y composición de dependencias.
- Registro central de rutas por nombres.
- `AppShell` debe recibir destinos y configuración, no importar pantallas
  internas de todas las features.

### `core/`

- `ApiConfig`, configuración Dio compartida, manejo de `ApiException`.
- Interceptor autenticado y contrato único de sesión/tokens.
- `flutter_secure_storage` y utilidades transversales.
- Nunca contener lógica específica de OCR, clientes o órdenes.

### `shared/`

- Componentes visuales reutilizables: encabezados, tarjetas de formulario,
  estados vacíos y chips.
- Convertidores o formatos solo si son reutilizables entre features.

### Feature

- Un feature no importa una pantalla interna de otro feature.
- Los datos se exponen mediante entidades, repositorios o controladores públicos.
- Los contratos se inyectan desde `app/` o composición raíz.
- Las pantallas no conocen el protocolo HTTP ni instalan Dio directamente.

## 9. Reglas de dependencia

1. `app` puede conocer todas las features.
2. Una feature puede usar `core`, `shared` y sus propios contratos.
3. Una feature no debe importar pantallas internas de otra feature.
4. La comunicación entre features se realiza mediante entidades, rutas o
   interfaces compartidas, no mediante construcción cruzada de widgets.
5. Navegación centralizada en `app/router`; el shell solo solicita destinos.
6. La configuración API es compartida. No duplicar `ApiConfig` o Dio.
7. Autenticación, sesión y tokens tienen una sola implementación.
8. Los modelos de dominio no importan Flutter ni widgets.
9. Los DTO/modelos JSON permanecen en `data/`.
10. Un módulo no debe depender de un modelo de UI de otro módulo.
11. El módulo de OCR puede producir una entidad revisada; no debe contener el
   cliente HTTP de órdenes.
12. La persistencia de cada feature se realiza por repositorio detrás de
   contratos explícitos.

## 10. Mapeo de archivos para una migración futura

| Actual | Destino sugerido |
|---|---|
| `auth/` | `features/auth/` conservando capas internas reales |
| `screens/app_shell.dart` y `_InicioScreen` | `features/home/presentation/` |
| `screens/ocr_demo_screen.dart`, `services/ocr_*`, `order_interpreter.dart`, `ocr_models.dart` | `features/ocr/` |
| `screens/order_review_screen.dart`, `order_review_service.dart` | `features/ocr/presentation/review` y `domain` |
| `screens/clientes*`, `detalhes_cliente*`, `cadastros_models.dart` | `features/clients/` |
| `screens/funcionarios*`, `detalhes_funcionario*`, `cadastros_models.dart` | `features/employees/` |
| `screens/meu_perfil_screen.dart` | `features/profile/presentation/` |
| `widgets/cadastro_widgets.dart` | `shared/widgets/` o `shared/presentation/widgets/` |
| `utils/brazilian_number_parser.dart` | `features/ocr/domain` o `core/utils` si se usa más de OCR |

La migración física no forma parte de esta auditoría.

## 11. Riesgos técnicos y deuda

- `OcrReconstructionService` tiene reglas específicas que podrían ocultar
  falsos positivos si se generalizan sin datos nuevos.
- La UI usa textos mixtos entre portugués y español; el idioma objetivo debe
  normalizarse a portugués de Brasil sin mezclar cadenas por feature.
- No existe inyección formal: las instancias se crean en `main.dart` o en
  constructores de pantalla.
- El estado local de pantallas y registros demostráticos puede divergir cuando
  se reemplacen por API.
- Los modelos OCR tienen demasiados campos opcionales y marcadores de confianza;
  conviene separarlos como entidad OCR revisada y DTO persistible.
- La documentación de backend para Clientes/Órdenes no significa integración
  frontend completa.
- Web tiene configuración CORS que debe mantenerse fuera del paquete Flutter.
- Supabase Storage debe permanecer exclusivo del backend; nunca exponer credenciales
  ni rutas internas al frontend.

## 12. Verificación realizada

- Inspección de `lib/`, `test/`, `pubspec.yaml`, configuración Android/iOS/Web
  y documentación relacionada.
- Búsqueda de gestores de estado, navegación, HTTP, persistencia y almacenamiento.
- Contraste del frontend con los contratos backend existentes.
- Ejecución de `flutter test`: todas las pruebas pasaron.

## 13. Estado después de R7.1

R7.1 realizó una reorganización mínima y verificable:

```text
mobile/app_flutter/lib/
├── app/
│   └── app.dart
├── core/
│   ├── config/
│   │   └── api_config.dart
│   ├── network/
│   │   ├── api_exception.dart
│   │   └── auth_api_client.dart
│   ├── security/
│   │   └── token_storage.dart
│   └── theme/
│       └── app_theme.dart
├── shared/
│   └── widgets/
│       └── cadastro_widgets.dart
├── auth/
├── models/
├── screens/
├── services/
└── utils/
```

### Movimientos realizados

- `auth/api_config.dart` → `core/config/api_config.dart`.
- `auth/network/api_exception.dart` → `core/network/api_exception.dart`.
- `auth/network/auth_api_client.dart` → `core/network/auth_api_client.dart`.
- `auth/storage/token_storage.dart` → `core/security/token_storage.dart`.
- `widgets/cadastro_widgets.dart` → `shared/widgets/cadastro_widgets.dart`.
- Composición visual de `main.dart` → `app/app.dart`.
- Tema de `main.dart` → `core/theme/app_theme.dart`.

### Protección verificable

No se modificaron endpoints, modelos API, interceptor, renovaciones, cálculos
OCR, validaciones ni navegación. Se actualizaron únicamente imports y
composición raíz. El `AuthApiClient` y el almacenamiento seguro permanecen
como una única implementación.

`cadastro_widgets.dart` quedó compartido porque lo utilizan Inicio, clientes,
funcionarios y perfil. Los servicios OCR, los modelos OCR y las pantallas
funcionales no se migraron en esta fase.

### Pendiente

- Crear las features funcionales con carpetas reales y migrar por módulo.
- Centralizar rutas/navegación.
- Separar `AppShell` y el dashboard de Inicio.
- Extraer entidades/repositories para clientes, funcionarios y perfil.
- Integrar órdenes solo después de confirmar contratos y diseño de datos.
- Mantener los archivos actuales de OCR sin cambios funcionales hasta R7.2.

## 14. Estado después de R7.2

R7.2 trasladó el módulo de autenticación a la estructura por funcionalidades,
sin modificar implementación, endpoints, modelos JSON o comportamiento.

```text
lib/features/auth/
├── data/
│   ├── models/
│   │   └── auth_models.dart
│   └── repositories/
│       └── auth_repository.dart
└── presentation/
    ├── controllers/
    │   └── session_controller.dart
    └── screens/
        ├── auth_gate.dart
        └── authentication_screen.dart
```

No se creó una capa `domain/` porque no aportaría una abstracción adicional:
los modelos existentes representan contratos y respuestas de autenticación,
mientras que `AuthRepository` ya encapsula el contrato HTTP. Tampoco se creó
otro datasource ni gestor de estado.

### Flujo de autenticación

1. `main.dart` crea `ApiConfig`, `SecureTokenStorage`, `AuthApiClient`,
   `AuthRepository` y `SessionController`.
2. `app/app.dart` entrega `AuthGate` al `MaterialApp`.
3. `AuthGate` observa `SessionController` y muestra carga, autenticación o
   `AppShell`.
4. `AuthRepository` comunica login, registro, `/auth/me`, refresh y logout.
5. `AuthApiClient` y `TokenStorage`, ubicados en core, mantienen una única
   implementación de Dio, interceptor, refresh y almacenamiento seguro.

### Dependencias

- Auth data consume `core/network` y `core/security`.
- Auth presentation consume Auth data y core solamente cuando corresponde.
- `app/` coordina la creación e inyección de `SessionController`.
- `AppShell` y el OCR consumen `SessionController` desde su nueva ubicación.

### Validación R7.2

- `flutter analyze`: 0 problemas.
- `flutter test`: 73 pruebas aprobadas.
- `flutter build apk --debug`: aprobado.
- `flutter build web --dart-define=API_BASE_URL=http://localhost:3000`: aprobado.

## 15. Estado después de R7.3

R7.3 separó el contenido de Inicio de la navegación global:

```text
lib/app/navigation/app_shell.dart
lib/features/home/presentation/screens/home_screen.dart
```

- `AppShell` conserva `NavigationBar`, `NavigationRail`, selección activa,
  `IndexedStack` y referencias temporales a pantallas existentes.
- `HomeScreen` contiene el dashboard y sus tarjetas; no controla sesión ni
  navegación.
- `AuthGate` importa la nueva ubicación de `AppShell`.
- No se introdujo enrutador externo ni dependencias nuevas.
- Las pantallas de Clientes, Funcionarios, Perfil y OCR permanecen en
  `lib/screens/` y son referenciadas temporalmente por AppShell.
- El comportamiento móvil/desktop, colores y navegación permaneció igual.

Validación R7.3:

- `flutter analyze`: 0 problemas.
- `flutter test`: 76 pruebas aprobadas.
- `flutter build apk --debug`: aprobado.
- `flutter build web --dart-define=API_BASE_URL=http://localhost:3000`: aprobado.

No se encontraron implementaciones duplicadas de Dio, interceptor, refresh ni
TokenStorage. El repositorio anterior `lib/auth/` fue eliminado después de
comprobar y actualizar todas las referencias.
