# Mapa de módulos frontend

## Estado R7.1

R7.1 prepara la infraestructura global sin reubicar toda la aplicación.

## App

- Ubicación: `lib/app/`
- Responsabilidad: composición raíz y temas de aplicación.
- Archivos:
  - `app/app.dart`: `OcrDemoApp` y `ConfigurationErrorApp`.
- Dependencias: `auth/AuthGate`, `auth/SessionController`, `core/theme`.

## Core

### Configuración

- `core/config/api_config.dart`: valida `API_BASE_URL`.

### Red

- `core/network/auth_api_client.dart`: único cliente Dio, Bearer, refresh
  single-flight e interceptores.
- `core/network/api_exception.dart`: normalización de errores HTTP.

### Seguridad

- `core/security/token_storage.dart`: una única implementación de acceso seguro
  para access y refresh tokens.

### Tema

- `core/theme/app_theme.dart`: tema y tema de error extraídos sin cambios visuales.

## Shared

- `shared/widgets/cadastro_widgets.dart`: widgets reutilizados por Inicio,
  clientes, funcionarios y perfil.
- Contiene `SectionHeader`, `FormCard`, `PrimaryActionButton`,
  `EmptyCadastros` y `StatusChip`.

## Auth — modularizado en R7.2

- Ubicación: `lib/features/auth/`
- Responsabilidad: login, registro, sesión, AuthGate, logout y renovación.
- Data:
  - `data/models/auth_models.dart`.
  - `data/repositories/auth_repository.dart`.
- Presentation:
  - `presentation/controllers/session_controller.dart`.
  - `presentation/screens/auth_gate.dart`.
  - `presentation/screens/authentication_screen.dart`.
- Domain no se creó porque no aportaría una entidad o contrato adicional.
- Dependencias: `core/config`, `core/network` y `core/security`.
- Estado: implementación conservada sin cambios funcionales.

## App Navigation — modularizado en R7.3

- Ubicación: `lib/app/navigation/app_shell.dart`.
- Responsabilidad: navegación móvil/desktop, selección de pestaña y composición
  de pantallas.
- Referencias temporales: Clientes, Funcionarios, Perfil y OCR desde
  `lib/screens/`.
- Estado: no usa rutas nombradas ni paquetes de navegación adicionales.

## Home — modularizado parcialmente en R7.3

- Ubicación: `lib/features/home/presentation/screens/home_screen.dart`.
- Responsabilidad: dashboard, métricas locales y accesos visuales.
- Home no conoce autenticación ni decide navegación global.
- El widget específico de métricas permanece dentro de `home_screen.dart`.

## Home — pendiente

- Ubicación actual: `lib/screens/app_shell.dart`
- Responsabilidad mezclada: navegación móvil/desktop, Inicio y composición de
  clientes, funcionarios, perfil y OCR.
- Estado: no migrado en R7.1.

## Clients — pendiente

- Archivos actuales: `screens/clientes_screen.dart`,
  `cadastro_cliente_screen.dart`, `detalhes_cliente_screen.dart`.
- Modelo local: `models/cadastros_models.dart`.
- Estado: demostrativo, sin integración API.

## Employees — pendiente

- Archivos actuales: `screens/funcionarios_screen.dart`,
  `cadastro_funcionario_screen.dart`, `detalhes_funcionario_screen.dart`.
- Modelo local: `models/cadastros_models.dart`.
- Estado: demostrativo, sin API confirmada.
- Las especialidades se mantienen independientes de roles OWNER/MANAGER.

## Profile — pendiente

- Archivo actual: `screens/meu_perfil_screen.dart`.
- Estado: datos e imágenes locales, sin persistencia.

## OCR — pendiente

- Pantallas: `screens/ocr_demo_screen.dart`,
  `screens/order_review_screen.dart`.
- Servicios: `services/document_image_service.dart`,
  `image_preprocessor.dart`, `ocr_service.dart`, `ocr_reconstruction_service.dart`,
  `order_interpreter.dart`, `order_review_service.dart`.
- Modelos: `models/ocr_models.dart`.
- Utilidad específica: `utils/brazilian_number_parser.dart`.
- Estado: implementado localmente y protegido.

## Service Orders — pendiente

- Solo existe revisión OCR en memoria.
- No existe integración actual con `/api/v1/service-orders`.
- No se creó una implementación ficticia.

## Dependencias actuales

- Auth consume core config, network y security.
- Las pantallas de cadastros consumen shared widgets.
- `AppShell` importa directamente las pantallas de cada módulo.
- No hay rutas centrales ni gestor de estado nuevo.
- No existe dependencia circular nueva.

## Archivos que no se migraron

- Todos los módulos funcionales.
- Servicios OCR.
- Modelos OCR y de cadastros.
- Navegación `AppShell`.
- Utilidades brasileñas.
