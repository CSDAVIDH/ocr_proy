# Plan recomendado de reorganización frontend

Este documento propone una migración futura. No describe cambios aplicados ni
autoriza una refactorización en esta etapa.

## 1. Principios

- No alterar login, registro, renovación, interceptor, almacenamiento seguro,
  `AuthGate`, OCR, reconstrucción OCR, cálculos, validaciones ni navegación.
- Mantener comportamiento existente durante movimientos de archivos.
- Migrar por feature y con pruebas verdes después de cada fase.
- No crear capas vacías ni abstraer anticipadamente.
- No inventar endpoints ni contratos que no estén implementados.
- Respetar una sola membresía/taller por usuario.

## 2. Secuencia recomendada

### Fase 1: bases compartidas

1. Crear `app/router/` con rutas existentes.
2. Crear `core/config/` para `ApiConfig`.
3. Crear `core/network/` para el Dio autenticado compartido.
4. Crear `core/storage/` para la implementación segura de tokens.
5. Crear `shared/widgets/` a partir de `cadastro_widgets.dart`.

Criterio de salida: autenticación y todas las pruebas relacionadas pasan sin
cambios funcionales.

### Fase 2: autenticación

1. Mover `auth/` debajo de `features/auth/`.
2. Mantener `data/`, `presentation/` y la sesión actual.
3. Separar solo si aparece una abstracción útil; no introducir domain vacío.
4. Hacer que `AuthGate` y `SessionController` sean consumidos por composición app.

Criterio de salida: login, registro, restore, refresh, logout y token storage
tienen las mismas responsabilidades y pruebas.

### Fase 3: inicio y shell

1. Extraer `_InicioScreen` hacia `features/home/presentation`.
2. Reducir `AppShell` a navegación y composición.
3. Centralizar rutas y callbacks.
4. Mantener datos locales hasta que exista un dashboard API.

Criterio de salida: el shell no importa pantallas internas de features.

### Fase 4: OCR y revisión

1. Mover imágenes, preprocesamiento, OCR y reconstrucción a `features/ocr/data`
   o `features/ocr/domain` según la dependencia real.
2. Mantener los modelos OCR sin dependencias Flutter.
3. Dividir captura y revisión en widgets/pantallas separadas.
4. Extraer un controlador ChangeNotifier solo si el estado justifica esa
   separación.
5. Mantener los cálculos `BigInt` y las reglas de validación sin cambios.

Criterio de salida: las pruebas OCR/revisión pasan y no existe backend nuevo.

### Fase 5: clientes

1. Crear entidad `Client` separada del widget.
2. Crear contrato de repositorio y datasource HTTP cuando se vaya a implementar.
3. Adaptar formularios y detalles a la entidad.
4. Integrar únicamente los endpoints backend documentados.

Criterio de salida: no datos locales ocultos en producción y paginación/búsqueda
coherentes con API.

### Fase 6: funcionarios

1. Crear feature independiente `employees`.
2. Decidir un contrato backend antes de implementar persistencia.
3. Separar especialidad, vínculo y estado activo en modelos de dominio.

Criterio de salida: no se inventa una API y las pantallas locales no confían en
datos constantes.

### Fase 7: perfil

1. Extraer selección de imagen y datos del taller en `profile`.
2. Implementar persistencia/backend solo después de definir contratos.
3. Mantener foto/logo fuera del almacenamiento seguro de tokens.

### Fase 8: órdenes de servicio

1. Crear `features/service_orders/domain` con entidad, item y repository.
2. Crear `data` con DTO y datasource NestJS.
3. Crear pantallas de listado, detalle y edición únicamente con backend confirmado.
4. Diseñar un contrato explícito entre OCR revisado y creación de orden.
5. Conservar observaciones OCR separadas de `service_orders.notes`.
6. Gestionar documentos por API/backend; nunca usar service role key en Flutter.

Criterio de salida: la revisión OCR puede convertirse en datos persistibles sin
dependencias de pantallas y sin usar campos no definidos por el backend.

## 3. Dependencias objetivo

- `presentation -> domain -> data` solo dentro de una feature.
- `presentation -> core/shared`.
- `data -> core`.
- Ninguna feature importa una pantalla de otra feature.
- La navegación se resuelve por rutas centrales.
- Las features usan repositorios; las pantallas no llaman HTTP.

## 4. Protección de comportamiento

Antes de cada movimiento se debe ejecutar al menos:

```sh
cd mobile/app_flutter
flutter test
flutter analyze
```

No modificar la semántica durante fases de movimiento. Si una prueba revela
diferencias, revertir la reorganización de esa fase antes de corregir código
funcional.

## 5. Orden de verificación

1. Verificar login/registro y restauración.
2. Verificar refresh y logout.
3. Verificar captura/crop/preprocesamiento OCR.
4. Verificar cálculos y validaciones de revisión.
5. Verificar navegación móvil y rail desktop.
6. Verificar clientes/funcionarios/perfil solo visualmente mientras sigan locales.
7. Verificar web y plataformas nativas por configuración separada.

## Estado R7.1 ejecutado

Se completó la fase de preparación sin migración masiva:

- Se creó `app/app.dart` para la composición principal.
- Se creó `core/config/api_config.dart`.
- Se creó `core/network/api_exception.dart`.
- Se creó `core/network/auth_api_client.dart`.
- Se creó `core/security/token_storage.dart`.
- Se creó `core/theme/app_theme.dart`.
- Se creó `shared/widgets/cadastro_widgets.dart`.
- Se actualizaron imports de aplicación y pruebas.

No se movieron autenticación interna, pantallas, modelos OCR, servicios OCR,
modelos de cadastros ni navegación de `AppShell`.

Validación posterior:

- `flutter analyze`: 0 problemas.
- `flutter test`: 73 pruebas aprobadas.
- `flutter build apk --debug`: aprobado.
- `flutter build web --dart-define=API_BASE_URL=http://localhost:3000`: aprobado.

## Riesgos detectados

- El repositorio raíz no está inicializado como Git en el entorno, por lo que no
  pudo comprobarse `git status` ni producirse un diff con Git.
- `AppShell` todavía conoce todos los módulos.
- La organización por feature no está creada en contenido; solo están los
  componentes core/shared necesarios.
- No hay enrutador centralizado.
- Los datos locales de clientes, funcionarios y perfil pueden confundir
  persistencia real con demostración.
- OCR conserva alguna lógica específica del caso real dentro del servicio de
  reconstrucción y debe migrarse sin alterarla.

## Estado R7.2 ejecutado

Se completó la modularización de autenticación:

- Movidos modelos y repositorio a `features/auth/data`.
- Movidos AuthGate, formulario y SessionController a
  `features/auth/presentation`.
- Actualizados imports de `main.dart`, `app/app.dart`, `AppShell`, OCR y pruebas.
- Eliminado `lib/auth/` después de comprobar que no quedaban referencias.
- Conservado core como única ubicación de configuración API, Dio, interceptor,
  errores HTTP y almacenamiento seguro.
- No se creó domain ni una abstracción artificial.
- No se creó un gestor de estado nuevo.
- No se modificó ninguna regla de autenticación, JWT, navegación o presentación.

Validación posterior:

- `flutter analyze`: 0 problemas.
- `flutter test`: 73 pruebas aprobadas.
- `flutter build apk --debug`: aprobado.
- `flutter build web --dart-define=API_BASE_URL=http://localhost:3000`: aprobado.

## Riesgos detectados

- Git no está inicializado en el entorno, por lo que no existe un diff o
  punto de recuperación automático.
- Los nombres públicos permanecen en sus clases originales y solo cambió su
  ubicación de paquete.
- `lib/screens/` todavía contiene pantallas de los demás módulos.
- No existe enrutador centralizado.
- Los datos locales de clientes, funcionarios y perfil pueden confundirse con
  persistencia real.

## Estado R7.3 ejecutado

Se completó la separación de Home y navegación:

- `HomeScreen` se trasladó a `features/home/presentation/screens`.
- `AppShell` se trasladó a `app/navigation`.
- `AuthGate` fue actualizado para importar la nueva shell.
- La navegación conservó `NavigationBar`, `NavigationRail`, `IndexedStack` y
  el umbral de 900 px.
- Clientes, Funcionarios, Perfil y OCR continúan temporalmente en `lib/screens/`.
- Se añadieron tres pruebas responsive/básicas de shell.

Validación posterior:

- `flutter analyze`: 0 problemas.
- `flutter test`: 76 pruebas aprobadas.
- `flutter build apk --debug`: aprobado.
- `flutter build web --dart-define=API_BASE_URL=http://localhost:3000`: aprobado.

## Riesgos detectados

- Git no está inicializado en el entorno, por lo que no existe diff automático.
- AppShell todavía importa pantallas de módulos aún no migrados.
- No existe enrutador centralizado con rutas nombradas.
- Los accesos rápidos de Home siguen sin acción; no se implementó navegación
  nueva ni funcionalidad pendiente.

## Próxima etapa recomendada

R7.4 puede migrar el módulo OCR completo o primero migrar clientes. Se
recomienda OCR únicamente si las pruebas sintéticas y las pantallas legadas
pueden preservarse sin cambios. No avanzar automáticamente.
