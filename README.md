# Plansol

App Android en desarrollo, hecha con Flutter, para conectar a quienes necesitan una mano con quienes pueden hacer el trabajo. Interfaz en español, con ejemplos de Barranco, Miraflores y Surco y presupuestos en soles.

## Ejecutar

Requiere Flutter 3.47 o posterior y Dart 3.13.5 o posterior.

```sh
flutter pub get
flutter devices
flutter run -d <id-del-dispositivo-android>
```

Conecta un teléfono con depuración USB habilitada y autoriza el equipo desde el teléfono, o inicia un emulador desde Android Studio. Para crear un APK de desarrollo para un teléfono ARM64:

```sh
flutter build apk --debug --target-platform android-arm64
```

El APK se genera en `build/app/outputs/flutter-apk/app-debug.apk`. Android es la plataforma principal; la vista web queda como apoyo para revisar el diseño.

## Publicar por pantallas

**Necesito una mano** abre un flujo a pantalla completa con cinco rutas:

1. **Categoría:** elegir el tipo de trabajo.
2. **Descripción:** título y detalles del trabajo.
3. **Lugar y fecha:** zona de Lima, distrito, dirección escrita por quien publica y disponibilidad opcional.
4. **Presupuesto:** monto y materiales o herramientas opcionales.
5. **Revisión:** resumen con acceso directo para editar cada sección y confirmar la publicación.

El botón Atrás de Android y la flecha de navegación regresan una pantalla sin borrar el borrador. Editar desde la revisión vuelve al resumen al guardar. Cada paso valida sus campos y el trabajo solo se crea tras la confirmación final. El botón Continuar permanece sobre el teclado. Salir del flujo descarta este borrador en memoria.

## Ubicación y contacto

La ubicación se selecciona manualmente. El catálogo local contiene los 43 distritos de la provincia de Lima, agrupados en Lima Centro, Norte, Este y Sur; Callao no forma parte de este catálogo. Cambiar de zona limpia la selección de distrito para evitar combinaciones incorrectas. El mismo catálogo se utiliza al publicar, elegir la comunidad y filtrar los trabajos. Se reconocen nombres comunes como Surco y Cercado de Lima.

La dirección es obligatoria al publicar, se escribe libremente y se muestra en la revisión y los detalles del trabajo. Las publicaciones iniciales no incluyen direcciones inventadas. No se obtiene una dirección por GPS ni se calcula distancia real.

Para postular, se requiere un celular peruano de nueve dígitos que empiece por 9; también se acepta el prefijo +51 y formatos con espacios o guiones. El correo es opcional y se valida únicamente si se completa. El contacto queda adjunto a la propuesta y se puede revisar y copiar desde **Mi actividad**. Sigue siendo información local del prototipo, sin envío de llamadas, SMS ni correos.

Fuentes del catálogo: [INEI: 43 distritos de Lima](https://www.gob.pe/institucion/inei/noticias/1092367-lima-supera-los-10-millones-400-mil-habitantes) y [MML: áreas interdistritales en PLANEFA 2025](https://sinia.minam.gob.pe/sites/default/files/archivos/public/docs/PLANEFA%202025.pdf). La agrupación de esta app sigue las áreas municipales: Centro (16), Norte (8), Este (8) y Sur (11).

## Recorridos del prototipo

### Buscar y postular · 0.4

1. **Explorar:** compara monto, distrito, trabajo y disponibilidad. El selector indica Toda Lima o el área que realmente filtra. Filtros muestra su cantidad y cada criterio activo puede quitarse por separado; Ordenar está junto a los resultados. Guardar búsqueda está en Opciones de búsqueda.
2. **Detalle:** una pantalla propia muestra las condiciones y mantiene visible Postular a este trabajo. Volver conserva la consulta, los filtros y el desplazamiento.
3. **Propuesta:** monto, presentación, celular obligatorio y correo opcional. Se conserva lo escrito al volver; Guardar borrador y salir permite retomarlo por trabajo durante esta sesión. Descartar borrador solicita confirmación.
4. **Confirmación:** el envío evita duplicados y elimina el borrador únicamente si tuvo éxito. Ver mi propuesta lleva directamente a Mi actividad. Los errores mantienen los datos y permiten corregir o reintentar.

El guardado continúa siendo local y síncrono; cerrar el proceso borra los datos. [Auditoría, decisiones y comparación antes/después](docs/ux-review.md).

- Explorar, buscar sin distinguir tildes, filtrar por categoría, zona, distrito y presupuesto y ordenar trabajos.
- Abrir los detalles, guardar trabajos y enviar una propuesta con monto, presentación, teléfono obligatorio y correo opcional. Se evita postular dos veces al mismo trabajo.
- Publicar un trabajo siguiendo las cinco pantallas y encontrarlo en **Mi actividad → Mis publicaciones**.
- Desde **Mi actividad → Mis propuestas**, proponer un acuerdo con alcance, monto y fecha. Permanece pendiente de la aceptación de la otra persona.
- En **Mis acuerdos**, revisar el ejemplo de Jorge, aceptarlo y marcarlo como completado con confirmación.

## Perfil y búsqueda laboral

- **Mi perfil laboral:** el avatar de la cabecera abre una pantalla para revisar y editar nombre, presentación, experiencia, oficios, hasta diez habilidades, distrito, disponibilidad y contacto opcional. No requiere cargar un CV. El botón Guardar se mantiene visible sobre el teclado.
- **Para ti:** recomienda trabajos según oficios, coincidencias de habilidades en el anuncio y distrito del perfil. Cada resultado explica sus coincidencias; no usa IA, distancias ni porcentajes de compatibilidad. Puedes ordenar por mejor coincidencia.
- **Filtros adicionales:** presupuesto mínimo y máximo, solo trabajos para hoy y ocultar trabajos donde ya postulaste. La búsqueda combina palabras sin distinguir tildes.
- **Búsquedas guardadas:** conserva consulta, categoría, zona, distrito, rango de presupuesto, filtros y orden. Se pueden abrir y eliminar desde Guardados. Los resultados se recalculan con los trabajos de la sesión; no hay alertas push ni por correo.
- **Postulación con perfil:** completa el teléfono y correo guardados para que puedas revisarlos y editarlos. Al enviar se conserva una copia de tu perfil de ese momento; editarlo después no cambia las propuestas anteriores.
- **Seguimiento:** Mi actividad permite filtrar por estado, ver el recorrido y retirar una propuesta con confirmación mientras no tenga acuerdo. Una propuesta retirada permanece en el historial y permite volver a postular. Los estados de acuerdo solo cambian con acciones sobre el acuerdo vinculado; no se simula que un empleador haya leído o aceptado una propuesta.

Referencias funcionales: [LinkedIn: recomendaciones por perfil y preferencias](https://www.linkedin.com/help/linkedin/answer/a512279/) e [Indeed: gestión de postulaciones](https://www.indeed.com/help/job-seekers/articles/4412589551757-my-jobs-managing-applied-jobs). Se conserva la identidad visual y el enfoque de trabajos locales de Plansol, sin integración con esas plataformas.

<img src="docs/profile-mobile.png" width="280" alt="Perfil laboral de ejemplo en Android"> <img src="docs/saved-searches-mobile.png" width="280" alt="Búsquedas y trabajos guardados en Android">

## Diseño

Fondo blanco cálido, texto carbón y un acento terracota. Tipografía DM Sans, títulos directos y listas de trabajos con separadores; la búsqueda aparece al abrir la app. Perfil dividido en secciones y publicación mediante cinco pantallas con selección de categorías en filas. La marca conserva un pequeño sol dibujado en Flutter.

Los cambios de sección usan transiciones cortas, guardar un trabajo anima el marcador y la selección de categoría responde con color y confirmación. Se respeta la opción del sistema para reducir las animaciones. En Android hay navegación inferior; la vista amplia incorpora un menú lateral.

<img src="docs/preview-mobile.png" width="280" alt="Inicio de Plansol con búsqueda y lista de trabajos"> <img src="docs/publish-category.png" width="280" alt="Selección de categoría en el flujo de publicación">

## Alcance

Los perfiles, trabajos y acuerdos iniciales son ficticios. El estado vive en memoria y se reinicia al recargar o cerrar la app. Las acciones no contactan a personas reales. No hay servidor, autenticación, mensajería, GPS ni procesamiento de pagos. Las nuevas publicaciones no reciben postulaciones automáticas; las propuestas de acuerdo propias no simulan la aceptación de la otra parte.

## Verificación

```sh
flutter analyze
flutter test
flutter build apk --debug --target-platform android-arm64
```

El código se organiza en `lib/app.dart` (navegación principal), `lib/jobs/` (detalle y postulación), `lib/publishing/` (rutas y borrador de publicación), `lib/location/` (catálogo de Lima y selector compartido), `lib/career/` (perfil y seguimiento), `lib/search/` (criterios guardables y coincidencias), `lib/sheets.dart` (acuerdos y paneles auxiliares), `lib/widgets.dart` (componentes), `lib/store.dart` (estado de la demo), `lib/models.dart`, `lib/validators.dart` y `lib/theme.dart`.
