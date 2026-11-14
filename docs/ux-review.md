# Recorrido de búsqueda y postulación · Plansol 0.4

## Contexto observado y elección

El README, las pantallas y los datos muestran una app Android para publicar trabajos puntuales y ofrecer ayuda en los distritos de Lima. La pantalla inicial es Explorar; ya existen búsqueda, propuestas con celular obligatorio y acuerdos. Son datos de demostración que duran la sesión, sin servidor, autenticación ni envío a terceros.

Se eligió **buscar → comparar → revisar → postular → ver la propuesta** porque es el recorrido de entrada más desarrollado. Es una inferencia de uso basada en esas rutas; no se dispone de analítica ni investigación con usuarios. Se conserva la identidad de DM Sans, blanco cálido, carbón y terracota.

## Auditoría y decisiones implementadas

| Hallazgo observado | Decisión visible | Tarea que facilita |
| --- | --- | --- |
| La prueba del formulario anterior confirmó que cerrar y abrir de nuevo borraba la presentación. | Borrador por trabajo al escribir, botón Guardar borrador y salir, y Continuar propuesta al regresar. | Interrumpir y retomar sin reescribir. |
| Un punto junto al icono de filtros no explicaba los criterios aplicados. | Filtros con nombre y cantidad; cada criterio activo se puede quitar por separado. | Entender y corregir una búsqueda. |
| El distrito de la comunidad se mostraba incluso cuando la lista aún abarcaba toda Lima. | El selector muestra Toda Lima o la zona y distrito que efectivamente filtran la lista. | Reconocer el alcance real de los resultados. |
| El monto aparecía al final de cada elemento, después de categoría, persona y descripción. | Monto y distrito al principio; título y disponibilidad inmediatamente después. | Comparar las mismas condiciones entre trabajos. |
| El formulario compartía un panel desplazable con todo el detalle y su acción quedaba después del contenido. | Detalle y propuesta en rutas propias con acciones al pie, dentro del área que se ajusta al teclado. | Encontrar Postular y terminar el formulario. |
| Guardar búsqueda competía con buscar y filtrar, aunque es una acción ocasional. | Se conserva en Opciones de búsqueda. Ordenar permanece junto a los resultados. | Concentrarse en encontrar un trabajo. |
| El éxito solo indicaba que se buscara otra sección. | Confirmación con texto e icono y acción Ver mi propuesta. | Continuar directamente a Mi actividad. |

Al volver del detalle se conservan consulta, filtros y desplazamiento. Los borradores se separan por trabajo, admiten datos todavía inválidos y se eliminan al enviar correctamente. Descartar exige confirmación; Conservar vuelve a la edición. La validación dirige al primer campo incorrecto. Un fallo de guardado conserva los datos, muestra el error al principio del formulario y permite reintentar.

## Regla visual y accesibilidad

La unidad de comparación es **monto + distrito + trabajo + disponibilidad**. No se agregaron métricas, reseñas ni estados de lectura ficticios. Las filas y sus divisores agrupan resultados; las superficies diferenciadas se reservan para avisos y selección.

ThemeData, ColorScheme y TextTheme definen los roles. AppLayout centraliza los tamaños repetidos del recorrido. Terracota identifica selecciones y elementos guardados; éxito tiene icono de confirmación y texto verde, y error usa texto explicativo rojo. Los estados no dependen solo del color. Se reforzaron el contraste y el peso de las etiquetas pequeñas.

Los contenidos permiten crecer con el texto. Se comprueban pantallas de 320 y 390 píxeles lógicos con texto al 160 % y 200 %, montos de seis cifras, nombres y títulos largos, valores ausentes y teclado de 280 píxeles. Se verifican etiquetas accesibles y objetivos táctiles de Android de 48 × 48 en las tres pantallas. El contraste de los roles de texto y estados del tema supera 4,5:1; el inicio también pasa la comprobación de contraste renderizado de Flutter. El logotipo conserva su tamaño como marca gráfica; el contenido usa el tamaño de texto del sistema. Las animaciones respetan movimiento reducido.

La revisión visual encontró un recorte de Mi actividad con texto al 200 % que no producía un error de desborde de Flutter. La altura de la navegación ahora se calcula con las etiquetas y el tamaño de texto; una comprobación adicional verifica que las etiquetas permanezcan dentro de la pantalla.

## Estados y alcance

- Comunidad vacía: publicar el primer trabajo.
- Sin coincidencias: cambiar la consulta o quitar filtros.
- Datos inválidos: error en el campo, foco y conservación de lo escrito.
- Guardado fallido: aviso, conservación de borrador y reintento.
- Doble toque: protección en la interfaz y deduplicación del estado.
- Éxito: confirmación y acceso a la propuesta real de la sesión.

El guardado sigue siendo local y síncrono. No se añaden esperas artificiales ni pantallas de carga o desconexión para un servicio que todavía no existe. No hay modo oscuro configurado en esta app. Cerrar el proceso elimina los datos, incluidos los borradores; la interfaz explica que se conservan durante la sesión.

## Capturas comparables

Antes y después del inicio y la propuesta se renderizaron a **390 × 844** píxeles lógicos, escala de texto 100 % y exportación 2×, mediante el motor de Flutter.

| Antes | Después |
| --- | --- |
| <img src="audit-before-home.png" width="260" alt="Inicio anterior"> | <img src="audit-after-home.png" width="260" alt="Inicio con filtros con nombre y comparación por monto"> |
| <img src="audit-before-application.png" width="260" alt="Propuesta dentro del detalle anterior"> | <img src="audit-after-application.png" width="260" alt="Formulario propio con envío y borrador visibles"> |

<img src="audit-after-detail.png" width="260" alt="Condiciones y acción Postular"> <img src="audit-after-success.png" width="260" alt="Confirmación y acceso directo a la propuesta">

## Verificación y límites

Las pruebas de `test/job_journey_test.dart` recorren interrupción, vuelta, conservación de búsqueda y posición, validación, envío duplicado, fallo y reintento, filtros individuales, vacío y sin coincidencias, guardado y descarte de borradores, texto grande, teclado y accesibilidad. Se mantienen las pruebas anteriores de publicación, ubicación, contacto y acuerdos.

- `flutter analyze --no-pub`: sin incidencias.
- `flutter test`: **49 pruebas correctas**, incluidas 12 nuevas del recorrido.
- `flutter build apk --debug --target-platform android-arm64`: compilación correcta de **0.4.0+4**.
- APK instalado y abierto en un **moto g24 power con Android 14**. La comprobación táctil se detuvo al detectar uso simultáneo del teléfono; no se considera completado el recorrido nativo.

Las capturas comparables son de widgets renderizados por Flutter. Las pruebas de teclado y texto grande usan insets y escala simulados. Quedan pendientes el recorrido completo en el teléfono y la lectura con TalkBack.

## Archivos principales

| Archivo | Responsabilidad |
| --- | --- |
| `lib/app.dart` | Explorar, filtros visibles, conservación de búsqueda y navegación. |
| `lib/jobs/job_details_page.dart` | Detalle, formulario, validación, borrador y confirmación. |
| `lib/store.dart`, `lib/models.dart`, `lib/validators.dart` | Borrador por trabajo y contrato de envío. |
| `lib/widgets.dart`, `lib/theme.dart` | Comparación por monto y distrito, roles visuales y áreas táctiles. |
| `lib/sheets.dart` | Retirada del formulario anterior integrado en un panel. |
| `test/job_journey_test.dart` | Regresiones del recorrido y accesibilidad. |
| `README.md`, `pubspec.yaml`, `docs/` | Alcance de la versión, auditoría y capturas actualizadas. |
