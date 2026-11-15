# Plansol 0.5 · plataforma local de empleos

## Alcance y prioridad

La instrucción directa fija **solo Lima** y una audiencia abierta: estudiantes y cualquier persona que necesite trabajo. El documento maestro se tomó como especificación funcional, subordinada a ese alcance. No se amplió el catálogo a todo Perú ni se exige un título académico. Prácticas, medio tiempo y empleos sin experiencia conviven con tiempo completo y trabajos puntuales.

El repositorio anterior era un prototipo sin servidor. Se eligió una API local en Python con SQLite para un entorno reproducible sin cuentas externas, Docker ni servicios contratados. No se despliega a producción. Flutter separa presentación y coordinación de la fuente de datos, siguiendo la [guía de arquitectura de Flutter](https://docs.flutter.dev/app-architecture/guide).

## Recorrido integrado

**Empleador → borrador → publicación → búsqueda candidata → revisión de datos → postulación → panel de candidatos → cambio de etapa → Mis empleos.** Entrevistas, mensajes, seguimiento externo, alertas, acuerdos puntuales y moderación se conectan con ese expediente.

La comparación pública usa **puesto + empleador + sueldo y periodo + distrito + jornada**. Sin experiencia, Medio tiempo, Prácticas y Puntuales son filtros reales. La dirección la escribe quien publica. Remoto significa remoto para personas de Lima.

La postulación conserva revisión del anuncio, respuestas, perfil y CV elegido. Las ediciones posteriores no reescriben expedientes. Pausar, cerrar o vencer una oferta impide nuevos envíos; los confirmados conservan su historial. Retirar no habilita otra postulación al mismo ID.

Los acuerdos anteriores se integran en trabajos puntuales, con aceptación de la otra persona. Preselección y notas personales del reclutador no alteran el estado visible del candidato.

## Antes y después

Capturas renderizadas por Flutter a **390 × 844 píxeles lógicos**, exportadas a 2×, con datos ficticios.

| 0.4 | 0.5 |
| --- | --- |
| <img src="audit-after-home.png" width="260" alt="Inicio anterior"> | <img src="platform-search.png" width="260" alt="Búsqueda laboral en Lima"> |
| <img src="audit-after-application.png" width="260" alt="Propuesta anterior"> | <img src="platform-application.png" width="260" alt="Postulación y elección de CV"> |

<img src="platform-review.png" width="260" alt="Revisión antes de enviar"> <img src="platform-publish.png" width="260" alt="Publicación por pasos"> <img src="platform-profile.png" width="260" alt="Perfil con educación y experiencia opcionales">

## Integridad y acceso

- Restricciones únicas para guardados, membresías, postulaciones, claves de envío y creación, alertas equivalentes y entregas.
- Comprobación de vacante abierta, expediente y primer evento en la misma transacción. Cierre y envío usan la misma fuente de datos.
- Búsqueda sin distinguir mayúsculas o acentos. Paginación por relevancia, fecha e ID con un límite temporal; los anuncios nuevos no se insertan entre páginas de una consulta.
- Cada lectura o escritura privada comprueba sesión y acceso. Los reclutadores necesitan asignación a la vacante. Propietarios y administradores operan solo dentro de su organización.
- Invitaciones vinculadas al destinatario, con vencimiento y consumo único. Protección del último propietario activo.
- Moderación tiene acceso mínimo al recurso reportado. Las decisiones guardan actor, motivo, objetivo y fecha.
- Avisos internos persistidos con el evento. El trabajador de alertas reintenta cada minuto respetando frecuencia y entregas anteriores.
- Sesión y borradores locales cifrados con [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage). Cliente HTTP inyectable con [http](https://pub.dev/packages/http). Selectores de archivos nativos.

## Desarrollo y ampliaciones pendientes

Registro y recuperación entregan códigos en un buzón local. Correo real, SMS, push, ATS, revisión documental de empresas, antivirus y almacenamiento externo necesitan integración y configuración. No se conectan proveedores por defecto.

No se muestra confirmación de lectura de mensajes. Una apertura externa nunca se presenta como postulación confirmada. Las métricas cuentan expedientes y personas que abrieron el destino externo, sin visitas inventadas.

El empleador tiene nombre, logotipo mediante enlace HTTPS, descripción, sector, distrito y web. Subir el archivo del logotipo directamente, acciones masivas, notas compartidas por equipo y notificaciones fuera de la app quedan como ampliaciones. El perfil visible voluntario comparte presentación, habilidades, distrito y disponibilidad; no comparte CV ni contacto.

Los enlaces `plansol://app/jobs/<id>` abren ofertas con la app instalada. No hay web pública para quien no tenga la app. El servidor local debe estar accesible por USB con `adb reverse`, o desde un emulador con `10.0.2.2`. El APK no constituye por sí solo un servicio desplegado.

La caché privada se borra al cerrar sesión. Los PDF exportados voluntariamente al almacenamiento elegido por la persona no son caché de la app. La eliminación de cuenta conserva expedientes enviados, mensajes compartidos y auditoría, como explica la pantalla; la política de conservación requiere definición operativa antes del lanzamiento público.

Se conserva el tema claro existente. No se incorporan pagos. Las clases del prototipo 0.4 siguen como referencia y regresión; no había datos persistidos que migrar. El flujo principal ahora usa `lib/platform/`.

## Verificación

Pruebas de servidor sobre bases temporales: recorrido entre roles, persistencia, duplicados, cierre concurrente, aislamiento, revocación, CV y preguntas versionadas, retiros, invitaciones, filtros, alertas, entrevistas, mensajes, acuerdos, moderación y transporte HTTP.

Pruebas Flutter: error/reintento, respuestas de búsqueda fuera de orden, validación, revisión y confirmación, cierre durante el formulario, borradores, pasos de publicación, anchos 320/390, texto al 200 % y teclado abierto. Se conservan las 49 pruebas anteriores.

Comprobación del 15/11/2026: `flutter analyze` sin incidencias; 59 pruebas Flutter y 23 pruebas del servidor aprobadas; APK debug ARM64 0.5.0 compilado. Las lecturas HTTP no pueden ejecutar comandos de escritura. Se revisaron las capturas de búsqueda, revisión, publicación y perfil. Los selectores de fecha y hora usan español de Perú.

La instalación y comprobación manual de esta versión en el teléfono quedan pendientes porque dejó de aparecer conectado por USB. TalkBack, selección y guardado de PDF en un dispositivo real y las integraciones con proveedores reales siguen pendientes.
