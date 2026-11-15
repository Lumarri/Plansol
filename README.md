# Plansol · trabajo en Lima

App **Android en Flutter** para estudiantes y cualquier persona que busque trabajo: prácticas, medio tiempo, tiempo completo, temporales y trabajos puntuales. Se puede publicar como negocio, organización o persona que necesita una mano.

**Solo Lima:** 43 distritos de la provincia, agrupados en Centro, Norte, Este y Sur. Callao no está incluido. Las ofertas remotas también requieren residir en Lima. Español, soles y hora de Lima. Celular obligatorio al postular, correo de contacto opcional y CV opcional salvo que la oferta lo solicite. No se exige educación superior ni experiencia para usar Plansol.

## Versión 0.5 · entorno de desarrollo

La app principal ahora usa un servidor local con SQLite. Cuentas, perfiles, ofertas, postulaciones, archivos y conversaciones sobreviven al cierre. Incluye datos ficticios y cuentas de cada rol. No hay despliegue a producción ni integración con LinkedIn o Indeed.

<img src="docs/platform-search.png" width="280" alt="Búsqueda de empleos en Lima"> <img src="docs/platform-review.png" width="280" alt="Revisión antes de postular">

## Ejecutar

Requiere Flutter 3.47 / Dart 3.13.5 o posteriores, Python 3.13 y Android SDK. El servidor usa la biblioteca estándar de Python, sin paquetes adicionales ni servicios de pago.

Primera terminal, desde la raíz:

```sh
python server/app.py --seed
```

Segunda terminal, con Android por USB:

```sh
flutter pub get
adb devices
adb -s <id-del-telefono> reverse tcp:8765 tcp:8765
flutter run -d <id-del-telefono>
```

La API escucha solo en `127.0.0.1:8765`. `adb reverse` conecta el teléfono al servidor de esta PC; deben mantenerse el servidor encendido y la conexión USB. Para emulador Android:

```sh
flutter run --dart-define=PLANSOL_API_URL=http://10.0.2.2:8765/api
```

En Windows, servidor oculto y conexión USB:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/start-dev.ps1 -Device <id-del-telefono>
```

El script acepta `-Python` y `-Adb` con rutas absolutas si no están en PATH. La opción de ejecución afecta solo a ese proceso. El PID y logs locales quedan en `server/data/`; se reutiliza un servidor ya activo.

Datos: `server/data/plansol.sqlite3`, excluido de Git junto con CV, códigos y sesiones. `--seed` es idempotente. Para otra base sin borrar la actual: `python server/app.py --db server/data/otra-demo.sqlite3 --seed --port 8766`, configurando después esa dirección en Flutter.

## Cuentas y recorrido entre roles

Todas las cuentas ficticias usan **`LimaDemo2026!`**. La pantalla de acceso permite probar estos roles con esas credenciales; los permisos se verifican en el servidor.

| Cuenta | Uso |
| --- | --- |
| `estudiante@plansol.test` | Candidata con estudios en curso. |
| `trabajador@plansol.test` | Otra cuenta candidata. |
| `empleador@plansol.test` | Propietaria de Café de Barrio, empresa ficticia. |
| `reclutador@plansol.test` | Reclutador con vacantes asignadas de ese espacio. |
| `otro.empleador@plansol.test` | Propietaria de Taller Vecinal, otra organización. |
| `moderador@plansol.test` | Reportes y revisión de empresas y vacantes. |

1. Entra como empleador. En **Tu cuenta**, elige **Café de Barrio → Vacantes → Publicar un trabajo**. Completa las cinco pantallas y publica.
2. Cierra sesión y entra como estudiante o trabajador. Busca la oferta, completa presentación y celular, revisa los datos y envía.
3. Entra como empleador. Abre **Candidatos → vacante → candidatura**. Confirma **En revisión**, escribe una nota privada o inicia una conversación.
4. Vuelve al candidato. **Mis empleos** muestra el estado confirmado y el historial. Puedes responder mensajes y entrevistas.
5. En trabajos puntuales, cualquiera de las dos partes puede proponer alcance, monto y fecha. La otra debe aceptar el acuerdo.

Los nuevos empleadores empiezan pendientes de revisión: pueden preparar borradores y enviar ofertas a moderación. Solo los revisados pueden publicar directamente. Aprobar o pedir correcciones registra actor y fundamento.

## Módulos funcionales

- **Acceso:** registro, verificación, inicio/cierre, recuperación, sesión cifrada en Android, exportación y eliminación. Los códigos se entregan a un buzón local, no por correo real.
- **Buscar:** puesto, habilidades y empleador; distrito/zona, modalidad, tipo, experiencia, fecha y salario comparable. Filtros removibles, orden y paginación estables, descarte de respuestas antiguas, contexto al volver y preferencias explícitas.
- **Perfil y CV:** presentación, experiencia, formación, habilidades, idiomas, certificaciones, portafolio, disponibilidad y preferencias. Visibilidad voluntaria sin contacto ni CV públicos. Biblioteca privada de PDF versionados.
- **Postular:** borradores, contacto precargado, elección de CV, preguntas, revisión previa y confirmación del servidor. Se conserva el perfil, oferta, respuestas y CV enviados, con reintentos sin duplicados.
- **Mis empleos:** guardados, postulaciones, entrevistas, archivados reversibles e historial. Retirar requiere confirmación y no permite otra postulación al mismo ID.
- **Seguimiento externo:** destino HTTPS con dominio visible, apertura separada de la postulación, registro manual y archivo. Los estados indican que fueron registrados por la persona candidata.
- **Alertas:** filtros reales, nombre, edición, pausa, frecuencia diaria/semanal y avisos internos deduplicados. El servidor comprueba vencimientos cada minuto. También se pueden seguir las nuevas vacantes de un empleador.
- **Empresa:** página pública, logotipo mediante enlace HTTPS, edición, equipo, invitaciones por destinatario con vencimiento, permisos, asignación de vacantes y protección del último propietario activo.
- **Reclutamiento:** publicador en cinco pasos, vista previa, editar, pausar, reactivar, cerrar y duplicar. Tablero por vacante con búsqueda, etapa, fecha, respuestas y preselección personal. Las notas son privadas de quien las escribe.
- **Entrevistas y mensajes:** propuesta, aceptación, cambio de horario, cancelación e historial en hora de Lima. Conversaciones iniciadas por un reclutador autorizado, mensajes persistentes, reintentos sin duplicados, silenciar y reportar.
- **Acuerdos puntuales:** alcance, monto y fecha, aceptación de la otra persona y registro de finalización.
- **Moderación:** reportes por cobros, suplantación, ofensas o engaño; prioridad, asignación, detalle y decisiones con motivo. Ocultar bloquea catálogo y enlace público, conservando el historial privado correspondiente.

## Verificación y recuperación de cuentas locales

Después de crear una cuenta o solicitar recuperación:

```sh
python server/manage.py code --email persona@example.test --purpose verify
python server/manage.py code --email persona@example.test --purpose reset
```

Introduce el código en la app. Vence en 20 minutos y se consume una vez. Correo real, SMS, push, ATS y videollamadas propias requieren integración. Las entrevistas remotas aceptan un enlace HTTPS proporcionado por el empleador.

## Datos y decisiones

Cada operación privada comprueba identidad, membresía activa, organización, vacante asignada y acceso al expediente. Esto incluye descargar CV y acceder por ID. Las escrituras usan transacciones; enviar y cerrar una vacante se resuelven en la misma base. Las versiones detectan cambios de otro reclutador.

Los PDF se comprueban por tamaño, cabecera y terminación; se rechazan scripts y archivos incrustados. No tienen URL pública. Este entorno no incorpora antivirus ni almacenamiento externo. No registra contactos, CV, mensajes o tokens en logs.

Los borradores de postulación se cifran en Android al escribir. **Guardar borrador y salir** los guarda también en el servidor. Cerrar sesión revoca la sesión y limpia la caché privada del dispositivo. Eliminar la cuenta borra perfil actual, búsquedas y borradores; conserva expedientes enviados, mensajes compartidos y auditoría según la política explicada en la app. Esa política requiere definición operativa antes de producción.

El prototipo 0.4 solo tenía estado en memoria, sin datos persistidos que migrar. Sus clases y pruebas se conservan como referencia y regresión; `lib/platform/` es el flujo principal. Los acuerdos anteriores se integran en la postulación de trabajos puntuales. [Auditoría anterior](docs/ux-review.md) · [Alcance, comparación y pendientes 0.5](docs/platform-implementation.md).

## Verificación y APK

```sh
python -m unittest discover -s server -p test_platform.py -v
flutter analyze
flutter test
flutter build apk --debug --target-platform android-arm64
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`. HTTP de desarrollo se permite solo en loopback y el host del emulador. Una distribución pública necesita API HTTPS y configuración propia.

Comprobación del 15/11/2026: análisis de Flutter sin incidencias, 59 pruebas Flutter y 23 del servidor aprobadas. Las pruebas cubren también el recorrido entre roles sobre HTTP real. APK debug ARM64 0.5.0 compilado. La instalación y prueba manual de esta versión en el teléfono, TalkBack y los selectores nativos de PDF quedan pendientes: el dispositivo dejó de estar conectado por USB.

## Archivos principales

| Ruta | Responsabilidad |
| --- | --- |
| `lib/platform/api.dart` | Cliente HTTP, sesión, borradores y coordinación. |
| `lib/platform/` | Búsqueda, postulación, candidato, empleador, mensajes y moderación. |
| `lib/platform/components.dart`, `lib/theme.dart` | Componentes y dirección visual compartida. |
| `lib/main.dart` | Entrada y enlaces propios a ofertas. |
| `server/domain.py` | Permisos y comandos transaccionales. |
| `server/migrations/` | Esquema versionado y unicidad. |
| `server/app.py`, `seed.py`, `manage.py` | HTTP local, alertas, cuentas ficticias y buzón. |
| `server/test_platform.py`, `test/platform_flow_test.dart` | Reglas entre roles y recorridos Flutter. |

Catálogo reutilizado: [INEI, distritos de Lima](https://www.gob.pe/institucion/inei/noticias/1092367-lima-supera-los-10-millones-400-mil-habitantes) y [MML, PLANEFA 2025](https://sinia.minam.gob.pe/sites/default/files/archivos/public/docs/PLANEFA%202025.pdf). Se mantiene DM Sans, fondo cálido, texto carbón y acento terracota.
