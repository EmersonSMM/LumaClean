# Correcciones 1, 2 y 4 — 17 de noviembre de 2026

Esta entrega actualiza la revisión inicial `REVISION_2026-11-17.md` para los tres puntos solicitados.

## 1. Seguridad al eliminar

Los motores de limpieza rápida, archivos grandes, duplicados, privacidad, desinstalación, analizador de disco y eliminación de servicios usan `FileOperations`. Se aplica la configuración de Papelera/simulación, se validan exclusiones también dentro de carpetas y se informa cada fallo. No se quitan flags de bloqueo ni se elevan privilegios automáticamente. Sobrescritura y vaciado de Papelera son operaciones explícitamente permanentes.

Los resultados guardan identidad, tamaño y fechas de modificación/cambio. Si ya no coinciden al ejecutar, se exige volver a escanear. Los duplicados, además, vuelven a calcular el SHA-256 completo tanto de la copia preservada como de la seleccionada antes de cada eliminación. Falta de original o contenido distinto bloquean la acción. Las lecturas del hash son acotadas en memoria.

La simulación del desinstalador ya no cierra procesos ni descarga servicios. Se eliminó `pgrep` por nombre y SIGKILL: solo se pide cierre normal a la copia exacta de la app; si sigue abierta, se aborta. Los contenedores compartidos y helpers requieren selección explícita. Los archivos de Xcode Archives, adjuntos de correo y Papelera no vienen preseleccionados en Smart Scan.

La sobrescritura tiene confirmación específica y rechaza enlaces duros, symlinks y directorios. Los textos ya no prometen eliminación física irrecuperable en SSD/APFS, snapshots o respaldos.

## 2. Permisos y resultados

Los escaneos de Smart Scan, archivos grandes, duplicados, privacidad, desinstalador y analizador publican rutas que no pudieron leer. La interfaz muestra un resultado parcial con rutas y motivos, además de un acceso a los ajustes de permisos. Un directorio sin acceso ya no se confunde con un directorio vacío. Las rutas opcionales de aplicaciones no instaladas se omiten sin generar falsos errores.

Smart Scan elimina solapamientos entre categorías antes de sumar y borrar. Los tamaños recursivos no siguen symlinks y evitan contar hardlinks repetidos dentro de cada árbol medido. El analizador calcula el contenido profundo en lugar de usar el tamaño del directorio al alcanzar el límite visual de profundidad. Las exclusiones aceptan `~/...` y los volúmenes excluidos se aplican a lecturas y operaciones de archivos.

El resumen distingue bytes procesados/simulados de la variación observada del espacio disponible por volumen. Mover a Papelera o simular no se anuncia como espacio físico liberado. El vaciado informa las rutas omitidas y ya no anuncia Papelera vacía cuando no se pudo comprobar su contenido.

## 4. Notificaciones y revisión programada

- Se usa UserNotifications para consultar el estado real y solicitar autorización al activar el interruptor. Arrancar la app no solicita permiso automáticamente. Ajustes distingue denegado, pendiente y permitido.
- Las alertas de RAM/disco usan los umbrales configurados y avisan una vez por episodio; pueden volver a avisar después de recuperarse. Un error de envío permite reintentar.
- La frecuencia puede ser desactivada, diaria, semanal o mensual. La revisión se programa a las 10:00 locales: diaria, lunes o día 1 del mes.
- Para funcionar con la app cerrada, el usuario configura la frecuencia desde una copia instalada en `/Applications`. Se registra un LaunchAgent de la sesión, sin privilegios de administrador. La app muestra los errores de registro y retira el agente al desactivar la función.
- El agente abre `lumaclean://scheduled-scan` en esa copia. El evento funciona mediante URL tanto si la app ya está abierta como si debe arrancar. Mientras la app está abierta, un control cada minuto procesa vencimientos y evita duplicaciones inmediatas.
- La programación ejecuta un **escaneo para revisión**, no un borrado desatendido. Avisa de que el resultado está listo y exige confirmación antes de limpiar los resultados programados. No sustituye una revisión manual que ya esté pendiente en pantalla.
- El próximo vencimiento y la última ejecución se guardan localmente. No funciona sin una sesión de usuario iniciada; launchd puede diferir la ejecución durante reposo. No es una promesa de ejecución exacta al segundo.

Referencias técnicas: [autorización de notificaciones, Apple](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications), [trabajos programados con launchd, Apple](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html).

## Verificación y alcance

- Se ejecuta el TestRunner histórico más las regresiones con datos temporales y ajustes/historial aislados.
- Las regresiones cubren cambios tras escanear, selección solapada, exclusiones anidadas/volúmenes/tilde, enlaces, simulación, Papelera con destino temporal de prueba, eliminación real de una copia temporal preservando otra, original modificado o ausente, copia modificada, directorio vacío frente a acceso denegado, simulación del desinstalador y rechazo de hardlinks en sobrescritura.
- El calendario prueba fechas locales, persistencia, prevención de duplicación inmediata, argumentos del agente, desactivación y fallo de bootstrap con restauración del archivo anterior. `launchctl` se sustituye por un ejecutor de prueba: no se instala ningún agente real durante la suite.
- Se verificó visualmente el arranque, la pantalla de Ajustes, el estado pendiente de notificaciones y la programación desactivada. No se concedieron permisos ni se ejecutaron limpiezas sobre datos del usuario.
- La autorización/entrega real de notificaciones y el arranque efectivo por launchd requieren una prueba de aceptación después de instalar y activar esas opciones en macOS. No se afirma que esa prueba esté realizada.

## Límites que permanecen

La validación de identidad reduce el riesgo de archivos obsoletos, pero FileManager no ofrece una transacción contra cambios simultáneos de todo un árbol: sigue existiendo una ventana entre comprobación y modificación, y los cambios dentro de descendientes de una carpeta no siempre alteran los metadatos de su raíz. No constituye protección absoluta contra un proceso malicioso que cambie rutas en ese instante.

El permiso FDA sigue siendo una comprobación conservadora, no una API oficial de consulta del estado TCC. No concede escritura de administrador ni evita SIP. La gestión completa de servicios privilegiados (punto 3) sigue fuera de esta entrega; tampoco hay garantía de cierre de helpers en segundo plano. Persisten advertencias de APIs SwiftUI obsoletas y los XCTest históricos separados aún no forman parte del TestRunner.

El bundle `LumaClean.app` se reconstruye; los DMG existentes no se actualizan en esta entrega. La firma local es ad-hoc salvo que se configure `CODE_SIGN_IDENTITY`, por lo que macOS puede pedir volver a otorgar permisos tras recompilar.
