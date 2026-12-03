# OCR móvil para órdenes de confección (etapas 8 y 9)

La app de demostración está en `mobile/app_flutter/`. El OCR se ejecuta en el
dispositivo con Google ML Kit y solo está configurado para Android e iOS. No
envía imágenes ni texto al backend, no persiste órdenes y no registra contenido
reconocido.

## Herramientas

Flutter estable se instala de forma persistente en `~/development/flutter`; el
perfil Bash del usuario agrega `bin` al `PATH`. En una terminal nueva:

```sh
flutter --version
flutter doctor -v
```

En Linux, instala Android Studio y el Android SDK, acepta las licencias y
conecta un emulador o dispositivo Android:

```sh
flutter doctor --android-licenses
flutter devices
```

La API de reconocimiento requiere Android API 21 o superior y compile SDK 36.
Para compilar o ejecutar en iOS se necesita macOS con Xcode 15.3 o superior y
un simulador o dispositivo; el deployment target del proyecto es iOS 15.5.

## Ejecutar y probar

Desde la carpeta de la app:

```sh
cd mobile/app_flutter
flutter pub get
flutter analyze
flutter test
flutter run
```

## Revisión manual (Etapa 9)

La primera vez, selecciona una imagen de galería o toma una fotografía.
Opcionalmente usa **Recortar**, luego **Ejecutar OCR**. El original que entrega
la cámara o galería no se modifica; la orientación y los ajustes de brillo y
contraste se aplican a una copia temporal que se elimina al terminar el OCR.
El recorte también crea una copia independiente.

Después de reconocer, se abre la revisión de la orden. El encabezado muestra
las fechas de emisión y entrega solo si están disponibles y un resumen de los
campos OCR marcados para verificar, sin inventar número de orden ni confianza.
La navegación se organiza en **Geral**, **Cliente**, **Produtos** y **Totais**.
Los campos de cliente opcionales no bloquean la revisión; su dirección queda
en una sección complementaria. Los detalles OCR generales se pueden expandir
desde **Geral**.

Cada producto o servicio aparece en una tarjeta con descripción, cantidad,
precio unitario, subtotal y observaciones específicas. Se pueden agregar,
duplicar y eliminar ítems; la eliminación pide confirmación. Código, modelo,
tamaño, color y unidad están en los detalles complementarios del ítem. Los
estados identifican claramente datos reconocidos, por revisar, no encontrados
(opcionales), manuales y calculados; no se muestra una confianza que el motor
no haya proporcionado. El botón del documento permite ampliar la fotografía
original y consultar el texto OCR completo. El recorte se usa solo como entrada
del OCR; no reemplaza la foto original. El tipo de documento se selecciona
manualmente: el OCR no puede decidir de forma fiable si una imagen contiene
escritura manual o una mezcla de texto impreso y manuscrito.

Se pueden corregir cantidades/precios y completar campos opcionales. Los
subtotales se recalculan con enteros decimales (`BigInt`) y los totales se
actualizan cuando los subtotales de todos los productos están disponibles.
Cantidades no positivas, precios negativos y fechas inválidas bloquean la
confirmación; las discrepancias de totales se muestran antes de permitir
continuar. Solo se presentan subtotal, descuento y total líquido disponibles;
no se estiman pagos, cargos ni saldos que el modelo no contiene. La orden
confirmada y la referencia a la foto se conservan en memoria mientras la
pantalla está abierta; todavía no se envían ni guardan.

Las **observaciones generales del servicio** son independientes de las
observaciones extraídas por OCR. Son opcionales, manuales y multilínea, con un
límite de 2.000 caracteres. Cada producto/servicio también puede tener sus
propias observaciones, separadas de las generales. Ninguna de estas notas se
completa mediante OCR y todas permanecen solo en memoria durante esta etapa.

## Reconstrucción OCR R4.1.1

La etapa R4.1.1 añadió una capa conservadora entre el texto OCR y el modelo de
revisión. La reconstrucción separa facção y cliente, conserva números de orden,
pedido y referencia como candidatos distintos, identifica las entregas de
servicio y al cliente, y organiza productos, tallas, colores, composiciones,
cantidades y totales disponibles. Los aviamentos siguen separados de los
productos facturables.

La reconstrucción del caso real de referencia produce ocho líneas candidatas:
cinco camisetes y tres calças, con cantidades y precios asociados cuando el
texto permite hacerlo. Los resultados se marcan como candidatos del OCR y
permiten corrección manual. No se presume una talla ni una composición cuando
no existe evidencia suficiente.

Se conserva la precisión decimal con `BigInt`. Además de validar subtotales,
fechas y cantidades individuales, la revisión compara la cantidad impresa con
la suma reconstruida y el total impreso con los subtotales reconocidos. Estas
advertencias no bloquean campos opcionales.

El backend ya tiene `service_orders.notes`, un texto libre usado actualmente
para notas generales de la orden (por ejemplo, un acuerdo de entrega). Como no
está definido contractualmente como instrucciones específicas de confección,
la revisión móvil mantiene `serviceObservations` separado y no mapea ni duplica
su contenido en `notes`. Si se decide persistir instrucciones de confección en
una etapa futura, habrá que definir si se amplía el contrato de `notes` o si se
requiere un campo independiente antes de modificar el esquema.

## Interpretación y precisión

- Los campos se localizan mediante etiquetas reconocibles, no mediante
  coordenadas fijas. Los productos solo se agrupan cuando se encuentran
  encabezados de tabla y posiciones de palabras suficientes para asociar
  columnas; cada fila queda marcada para revisión.
- Las fechas de emisión y entrega usan etiquetas distintas. Fechas sin
  etiqueta inequívoca no se asignan.
- Los importes se normalizan como cadenas decimales BRL; no se usa `double`.
  La comprobación de subtotales usa enteros `BigInt` y solo se ejecuta cuando
  cantidad, precio y subtotal fueron reconocidos.
- La confirmación de revisión devuelve un modelo estructurado en memoria junto
  con el resultado OCR y la ruta de la foto original. No conecta con NestJS,
  Supabase ni otra persistencia.
- La confianza que entrega ML Kit está disponible en Android, pero no en iOS.
  Cuando falta, el campo se marca para revisión. ML Kit Text Recognition no es
  un motor especializado de escritura manuscrita: su resultado puede ser
  incompleto o vacío.
- Se fija `google_mlkit_text_recognition` en la rama 0.17.x, que integra el
  reconocimiento iOS mediante CocoaPods. La migración 1.0.x a Swift Package
  Manager requiere añadir manualmente el bundle del modelo latino; se evita
  esa dependencia manual en esta etapa.
- El preprocesamiento corrige la orientación EXIF y aplica ajustes suaves de
  brillo/contraste. No hace corrección de perspectiva, eliminación de sombras
  ni mejora basada en IA.
- Las pruebas usan texto y geometría sintéticos, además de imágenes de prueba
  generadas en memoria; no hay una orden real de ejemplo disponible en el
  proyecto. El reconocimiento de la cámara/galería debe validarse en dispositivos
  reales para cada plataforma.

Los permisos de cámara y galería en iOS se explican al usuario en
`ios/Runner/Info.plist`. Las funciones de OCR permanecen desacopladas de la
pantalla; no se modificó el backend ni sus migraciones.
